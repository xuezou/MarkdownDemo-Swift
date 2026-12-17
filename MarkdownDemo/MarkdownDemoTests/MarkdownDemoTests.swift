//
//  MarkdownDemoTests.swift
//  MarkdownDemoTests
//
//  Created by 曹凯 on 2026/5/21.
//

import CoreGraphics
import Foundation
import SwiftUI
import Testing
import UniformTypeIdentifiers
@testable import MarkdownDemo

struct MarkdownDemoTests {
    private let sampleMarkdownTable = """
    | 类型 | 文档或风险 | 处理 |
    | --- | --- | --- |
    | 编辑指南 | 《Markdown 入门指南》 | 介绍标题、段落、列表以及行内代码的常用写法 |
    | 开放问题 | `Book Index` 的字段命名需要校对 | 保留当前示例，确认 `book.chapters` 的嵌套结构 |
    """

    private let sampleLongMarkdownTable = """
    | 类型 | 文档或风险 | 处理 |
    | --- | --- | --- |
    | 编辑指南 | 《Markdown 入门指南》 | 介绍标题、段落、列表以及行内代码的常用写法 |
    | 编辑指南 | 《章节与目录》 | 说明多级标题、章节编号、文内导航和书签命名规则 |
    | 编辑指南 | 《图文排版指南》 | 说明 PNG/JPEG 插图、图注、相对路径以及缺失文件的处理方式 |
    | 编辑指南 | 《代码示例》 | 介绍代码围栏、缩进和语言标识 |
    | 编辑指南 | 《引用与脚注》 | 约定引用来源、出处、页码与脚注格式 |
    | 编辑指南 | 《校对指南》 | 检查中文标点、数字、单位与中英文混排 |
    | 编辑指南 | 《术语表 Glossary》 | 统一书中出现的专业名词和缩写 |
    | 编辑指南 | 《封面设计》 | 说明字号、颜色、留白和封面插画尺寸 |
    | 编辑指南 | 《印刷和电子版》 | 对照不同格式的输出要求 |
    | 开放问题 | `Book Index` 的字段命名需要校对 | 保留当前示例，确认 `book.chapters` 的嵌套结构 |
    | 开放问题 | PDF 目录中的长标题可能换行 | 补充双行标题排版样例 |
    | 开放问题 | 附录是否单独编号 | 交由编辑确认 |
    """

    private let sampleMermaidFlowchart = """
    flowchart TD
        A([文档标签管理]) --> B{标签类型}
        B -->|系统标签| C[Inbox / Favorite 不可删改]
        B -->|自定义标签| D{用户操作}
        D -->|创建| E[创建标签]
        D -->|重命名| F[更新标签名]
        D -->|删除| G[删除标签]
        G --> H[关联文档回到 Inbox]
        C --> I([完成])
        E --> I
        F --> I
        H --> I
    """

    private let sampleMermaidSequenceDiagram = """
    sequenceDiagram
        participant U as 用户
        participant APP
        participant D as Draft / Cache
        participant API as 文档服务

        U->>APP: 发布草稿
        APP->>D: draft.read + assets.list
        D-->>APP: 草稿已载入
        APP->>API: 创建发布版本
        API-->>APP: Revision
        APP->>APP: 更新本地索引
        APP->>APP: published=true

        alt 存在附件
            APP->>D: assets.read
            D-->>APP: 附件已载入
        else 没有附件
            APP->>APP: 跳过附件上传
        end

        opt 邮件通知
            APP->>API: notify.subscribers
        end
    """

    @Test func defaultDocumentContainsWelcomeMarkdown() async throws {
        let document = MarkdownEditorDocument()

        #expect(document.markdown.contains("# Mano"))
    }

    @Test func documentDecodesUTF8MarkdownData() async throws {
        let document = try MarkdownEditorDocument(data: Data("# Loaded".utf8))

        #expect(document.markdown == "# Loaded")
    }

    @Test func documentRejectsNonUTF8Data() async throws {
        #expect(throws: MarkdownEditorDocumentError.invalidTextEncoding) {
            try MarkdownEditorDocument(data: Data([0xFF]))
        }
    }

    @Test func documentEncodesCurrentMarkdownAsUTF8() async throws {
        let document = MarkdownEditorDocument(markdown: "# Saved\n\n正文")

        #expect(document.fileData == Data("# Saved\n\n正文".utf8))
    }

    @Test func documentSupportsMarkdownAndPlainTextFiles() async throws {
        let readableTypes = MarkdownEditorDocument.readableContentTypes
        let writableTypes = MarkdownEditorDocument.writableContentTypes

        #expect(readableTypes.contains(.plainText))
        #expect(writableTypes.contains(.plainText))
        #expect(readableTypes.contains { $0.preferredFilenameExtension == "md" })
        #expect(writableTypes.contains { $0.preferredFilenameExtension == "md" })
        #if os(macOS)
        #expect(UTType(filenameExtension: "markdown") == readableTypes.first)
        #endif
    }

    @Test func documentProvidesNativeFileDocumentContract() async throws {
        func acceptsFileDocument<Document: FileDocument>(_: Document.Type) {}

        acceptsFileDocument(MarkdownEditorDocument.self)
    }

    @MainActor
    @Test func tableParserReadsHeaderAlignmentAndRows() async throws {
        let table = try #require(MarkdownTableParser.parse(sampleMarkdownTable))

        #expect(table.headers == ["类型", "文档或风险", "处理"])
        #expect(table.alignments == [.left, .left, .left])
        #expect(table.rows.count == 2)
        #expect(table.rows[1][1] == "`Book Index` 的字段命名需要校对")
    }

    @MainActor
    @Test func rendererDrawsMarkdownTableWithBordersAndFullContent() async throws {
        let rendered = String(MarkdownRenderer.render(markdown: sampleMarkdownTable).characters)

        #expect(rendered.contains("┌"))
        #expect(rendered.contains("┼"))
        #expect(rendered.contains("《Markdown 入门指南》"))
        #expect(rendered.contains("确认 book.chapters 的嵌套结构"))
    }

    @MainActor
    @Test func rendererRecognizesMermaidFlowchartFence() async throws {
        let mermaid = """
        ```mermaid
        flowchart TD
            A([文档标签管理]) --> B{标签类型}
        ```
        """

        let rendered = String(MarkdownRenderer.render(markdown: mermaid).characters)

        #expect(rendered.contains("Mermaid Flowchart"))
        #expect(rendered.contains("文档标签管理"))
        #expect(!rendered.contains("```mermaid"))
    }

    @MainActor
    @Test func mermaidParserReadsFlowchartNodesEdgesAndLabels() async throws {
        let flowchart = try #require(MermaidFlowchartParser.parse(sampleMermaidFlowchart))

        #expect(flowchart.direction == .topDown)
        #expect(flowchart.nodes.count == 9)
        #expect(flowchart.edges.count == 11)
        #expect(flowchart.node(id: "A")?.label == "文档标签管理")
        #expect(flowchart.node(id: "A")?.shape == .stadium)
        #expect(flowchart.node(id: "B")?.shape == .decision)
        #expect(flowchart.node(id: "C")?.shape == .process)
        #expect(flowchart.edges.contains { $0.from == "B" && $0.to == "C" && $0.label == "系统标签" })
    }

    @MainActor
    @Test func mermaidParserReadsSequenceParticipantsMessagesAndGroups() async throws {
        let diagram = try #require(MermaidSequenceDiagramParser.parse(sampleMermaidSequenceDiagram))

        #expect(diagram.participants.map(\.id) == ["U", "APP", "D", "API"])
        #expect(diagram.participant(id: "U")?.displayName == "用户")
        #expect(diagram.participant(id: "D")?.displayName == "Draft / Cache")
        #expect(diagram.messages.count == 11)
        #expect(diagram.messages.contains { $0.from == "APP" && $0.to == "APP" && $0.text == "published=true" })
        #expect(diagram.messages.contains { $0.from == "D" && $0.to == "APP" && $0.style == .dashed })
        #expect(diagram.statements.contains { $0 == .groupStart(kind: .alt, title: "存在附件") })
        #expect(diagram.statements.contains { $0 == .groupElse(title: "没有附件") })
        #expect(diagram.statements.contains { $0 == .groupStart(kind: .opt, title: "邮件通知") })
    }

    @MainActor
    @Test func mermaidDiagramParserClassifiesFlowchartsAndSequences() async throws {
        #expect(MermaidDiagramParser.kind(for: sampleMermaidFlowchart) == .flowchart)
        #expect(MermaidDiagramParser.kind(for: sampleMermaidSequenceDiagram) == .sequence)
    }

    @MainActor
    @Test func mermaidLayoutPlacesTargetsBelowSourcesForTopDownCharts() async throws {
        let flowchart = try #require(MermaidFlowchartParser.parse(sampleMermaidFlowchart))
        let layout = MermaidFlowchartLayoutEngine.layout(flowchart)

        let aFrame = try #require(layout.nodeFrames["A"])
        let bFrame = try #require(layout.nodeFrames["B"])
        let cFrame = try #require(layout.nodeFrames["C"])

        #expect(aFrame.minY < bFrame.minY)
        #expect(bFrame.minY < cFrame.minY)
        #expect(layout.size.width > 0)
        #expect(layout.size.height > 0)
    }

    @MainActor
    @Test func mermaidLayoutHonorsBottomTopDirection() async throws {
        let flowchart = try #require(MermaidFlowchartParser.parse("""
        flowchart BT
            A[Start] --> B[Finish]
        """))
        let layout = MermaidFlowchartLayoutEngine.layout(flowchart)

        let startFrame = try #require(layout.nodeFrames["A"])
        let finishFrame = try #require(layout.nodeFrames["B"])

        #expect(startFrame.minY > finishFrame.minY)
    }

    @MainActor
    @Test func mermaidLayoutHonorsRightLeftDirection() async throws {
        let flowchart = try #require(MermaidFlowchartParser.parse("""
        flowchart RL
            A[Start] --> B[Finish]
        """))
        let layout = MermaidFlowchartLayoutEngine.layout(flowchart)

        let startFrame = try #require(layout.nodeFrames["A"])
        let finishFrame = try #require(layout.nodeFrames["B"])

        #expect(startFrame.minX > finishFrame.minX)
    }

    @MainActor
    @Test func previewBlockParserSeparatesMermaidFenceFromMarkdown() async throws {
        let markdown = """
        # Title

        ```mermaid
        \(sampleMermaidFlowchart)
        ```

        After diagram.
        """

        let blocks = MarkdownPreviewBlockParser.parse(markdown)

        #expect(blocks.count == 3)
        guard case .markdown(let title) = blocks[0] else {
            Issue.record("First block should be Markdown")
            return
        }
        guard case .mermaid(let source) = blocks[1] else {
            Issue.record("Second block should be Mermaid")
            return
        }
        guard case .markdown(let tail) = blocks[2] else {
            Issue.record("Third block should be Markdown")
            return
        }

        #expect(title.contains("# Title"))
        #expect(source.contains("flowchart TD"))
        #expect(tail.contains("After diagram."))
    }

    @MainActor
    @Test func previewBlockParserSeparatesMarkdownTableFromSurroundingText() async throws {
        let markdown = """
        # Dependencies

        \(sampleLongMarkdownTable)

        After table.
        """

        let blocks = MarkdownPreviewBlockParser.parse(markdown)

        #expect(blocks.count == 3)
        guard case .markdown(let title) = blocks[0] else {
            Issue.record("First block should be Markdown")
            return
        }
        guard case .table(let table) = blocks[1] else {
            Issue.record("Second block should be a Markdown table")
            return
        }
        guard case .markdown(let tail) = blocks[2] else {
            Issue.record("Third block should be Markdown")
            return
        }

        #expect(title.contains("# Dependencies"))
        #expect(table.headers == ["类型", "文档或风险", "处理"])
        #expect(table.rows.count == 12)
        #expect(table.rows[9][1] == "`Book Index` 的字段命名需要校对")
        #expect(tail.contains("After table."))
    }

    @MainActor
    @Test func advancedMermaidSampleResourceExistsParsesAndIsDesensitized() async throws {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let projectURL = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let resourceURL = projectURL
            .appendingPathComponent("MarkdownDemo")
            .appendingPathComponent("Resources")
            .appendingPathComponent("TestCases")
            .appendingPathComponent("Advanced")
            .appendingPathComponent("06_Mermaid流程图.md")

        let content = try String(contentsOf: resourceURL, encoding: .utf8)
        #expect(content.contains("title: \"Mermaid 流程图\""))
        #expect(content.contains("category: \"advanced\""))
        #expect(content.contains("```mermaid"))

        let samples = [content, sampleMarkdownTable, sampleLongMarkdownTable,
                       sampleMermaidFlowchart, sampleMermaidSequenceDiagram]
        let previewFiles = ["MarkdownTableView.swift", "MermaidFlowchartView.swift", "MermaidSequenceDiagramView.swift"]
        let previews = try previewFiles.map { file in
            let url = projectURL.appendingPathComponent("MarkdownDemo").appendingPathComponent(file)
            let source = try String(contentsOf: url, encoding: .utf8)
            return source.components(separatedBy: "#Preview").dropFirst().joined(separator: "\n")
        }
        for sensitiveTerm in ["路线", "PRD", "MossCode", "PHI", "地图", "Segment", "POI", "Action", "Strava", "Komoot",
                              "DIAL", "stat.device", "sys.bind", "net.wifi", "data.routeData"] {
            for sample in samples + previews {
                #expect(!sample.contains(sensitiveTerm))
            }
        }

        let blocks = MarkdownPreviewBlockParser.parse(markdownBody(from: content))
        let mermaidSources = blocks.compactMap { block -> String? in
            if case .mermaid(let source) = block {
                return source
            }
            return nil
        }
        let source = try #require(mermaidSources.first)
        let flowchart = try #require(MermaidFlowchartParser.parse(source))

        #expect(flowchart.direction == .topDown)
        #expect(flowchart.nodes.count >= 6)
        #expect(flowchart.edges.contains { $0.label == "系统标签" })
        #expect(flowchart.edges.contains { $0.label == "自定义标签" })
    }

    private func markdownBody(from content: String) -> String {
        let parts = content.components(separatedBy: "---")
        guard parts.count >= 3 else {
            return content
        }
        return parts.dropFirst(2)
            .joined(separator: "---")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

}
