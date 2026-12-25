//
//  MarkdownEditorView.swift
//  MarkdownDemo
//

import SwiftUI

#if os(macOS)
import AppKit
import UniformTypeIdentifiers

struct MarkdownEditorView: View {
    @Binding var document: MarkdownEditorDocument
    let fileURL: URL?
    @Bindable var workspace: MarkdownWorkspace
    @State private var editorID = UUID()
    @Environment(\.controlActiveState) private var activation
    @State private var isOpeningFile = false
    @State private var openErrorMessage: String?
    @State private var mode = EditorMode.split
    @StateObject private var editor = MarkdownNativeEditorController()
    @StateObject private var imageImporter = MarkdownImageImportController()
    @State private var resourceNotice: String?
    @AppStorage("editor.darkPreview") private var darkPreview = false
    @AppStorage("editor.showOutline") private var showStandaloneSidebar = true
    @AppStorage("editor.followSelection") private var followSelection = true
    @State private var documentIndex = MarkdownDocumentIndex.empty
    @State private var previewTarget: MarkdownPreviewTarget?
    @State private var sourceOffset = 0
    private var theme: MarkdownTheme { darkPreview ? .dark : .light }
    @Environment(\.openDocument) private var openDocument

    init(document: Binding<MarkdownEditorDocument>, fileURL: URL? = nil, workspace: MarkdownWorkspace) {
        _document = document
        self.fileURL = fileURL
        self.workspace = workspace
    }

    private var indexSource: MarkdownDocumentIndex.Source { .init(text: document.markdown) }
    private var sidebarVisibility: Binding<Bool> {
        workspace.rootURL == nil ? $showStandaloneSidebar : $workspace.showsSidebar
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    if sidebarVisibility.wrappedValue {
                        sidebar
                        Divider()
                    }
                    VSplitView {
                        editorContent.frame(minHeight: 170)
                        if workspace.activeEditorID == editorID, let session = workspace.terminal, session.isVisible {
                            MarkdownTerminalPanel(workspace: workspace, session: session)
                                .frame(minHeight: 128, idealHeight: 220)
                        }
                    }
                }
                Divider()
                MarkdownStatisticsBar(markdown: document.markdown, workspace: workspace)
            }
            .toolbar {
                navigationToolbar
                documentToolbar
            }
            .fileImporter(
                isPresented: $isOpeningFile,
                allowedContentTypes: MarkdownEditorView.openableContentTypes,
                allowsMultipleSelection: false,
                onCompletion: openFile
            )
            .alert(alertTitle, isPresented: openErrorBinding) {
                Button("OK", role: .cancel) {
                    openErrorMessage = nil
                    imageImporter.errorMessage = nil
                    resourceNotice = nil
                }
            } message: {
                Text(openErrorMessage ?? imageImporter.errorMessage ?? resourceNotice ?? "")
            }
            .task(id: indexSource) { [source = indexSource] in
                guard source != documentIndex.source,
                      let index = try? await source.makeIndex(debounce: !documentIndex.source.text.isEmpty),
                      !Task.isCancelled, source == indexSource else { return }
                documentIndex = index
                updatePreviewPosition()
            }
            .onChange(of: editor.selectionLocation) {
                sourceOffset = editor.selectionLocation
                updatePreviewPosition()
            }
            .onChange(of: followSelection) { updatePreviewPosition(force: true) }
            .onChange(of: mode) { updatePreviewPosition(force: true) }
            .onChange(of: activation, initial: true) {
                if activation == .key { workspace.activeEditorID = editorID }
            }
            .onAppear { imageImporter.documentURL = fileURL }
            .onChange(of: fileURL) { previous, current in documentURLChanged(from: previous, to: current) }
            .onDisappear {
                imageImporter.cancel()
                if workspace.activeEditorID == editorID { workspace.activeEditorID = nil }
            }
        }
        .frame(minWidth: 760, minHeight: 360)
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            Picker("Sidebar", selection: $workspace.section) {
                Text("Files").tag(MarkdownWorkspace.Section.files)
                Text("Outline").tag(MarkdownWorkspace.Section.outline)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 10)
            .frame(height: 41)
            Divider()
            switch workspace.section {
            case .files:
                MarkdownWorkspaceView(workspace: workspace, currentURL: fileURL) { url in
                    openFile(at: url, inWorkspace: true)
                }
            case .outline:
                MarkdownOutlineView(
                    headings: documentIndex.headings,
                    selectedID: documentIndex.heading(atUTF16Offset: sourceOffset)?.id,
                    navigate: navigate
                )
            }
        }
        .frame(minWidth: 180, idealWidth: 210, maxWidth: 240)
        .background(.background)
    }

    @ToolbarContentBuilder private var navigationToolbar: some ToolbarContent {
        ToolbarItem {
            Toggle(isOn: sidebarVisibility) {
                Label("Sidebar", systemImage: "sidebar.left")
            }
            .toggleStyle(.button)
            .help(sidebarVisibility.wrappedValue ? "Hide Sidebar" : "Show Sidebar")
            .accessibilityIdentifier("editor.toggleOutline")
        }
        ToolbarItem {
            Button(action: workspace.chooseFolder) {
                Label("Open Folder...", systemImage: "folder")
            }
            .help("Open Folder")
            .accessibilityIdentifier("editor.openFolder")
        }
        ToolbarItem {
            Toggle(isOn: $followSelection) {
                Label("Follow Editing Position", systemImage: "link")
            }
            .toggleStyle(.button)
            .help(followSelection ? "Stop Following Editing Position" : "Follow Editing Position")
            .accessibilityIdentifier("editor.followSelection")
        }
        ToolbarItem {
            Button { darkPreview.toggle() } label: {
                Label("Preview Appearance", systemImage: darkPreview ? "sun.max" : "moon")
            }
            .help(darkPreview ? "Use Light Preview" : "Use Dark Preview")
        }
        ToolbarItem {
            Picker("Editor Mode", selection: $mode) {
                Label("Edit", systemImage: "square.and.pencil").tag(EditorMode.edit)
                Label("Split", systemImage: "rectangle.split.2x1").tag(EditorMode.split)
                Label("Read", systemImage: "book").tag(EditorMode.read)
            }
            .pickerStyle(.segmented)
            .labelStyle(.iconOnly)
            .help("Edit / Split / Read")
            .accessibilityIdentifier("editor.mode")
        }
    }

    @ToolbarContentBuilder private var documentToolbar: some ToolbarContent {
        ToolbarItem {
            Button { imageImporter.chooseImages(editor: editor) } label: {
                Label("Insert Image", systemImage: "photo.badge.plus")
            }
            .disabled(mode == .read || imageImporter.isBusy)
            .help("Insert Image")
            .accessibilityIdentifier("editor.insertImage")
        }
        ToolbarItem {
            Button { showFind(replace: false) } label: {
                Label("Find", systemImage: "magnifyingglass")
            }
            .keyboardShortcut("f", modifiers: .command)
            .help("Find")
        }
        ToolbarItem {
            Button { showFind(replace: true) } label: {
                Label("Replace", systemImage: "arrow.triangle.2.circlepath")
            }
            .keyboardShortcut("h", modifiers: [.command, .shift])
            .help("Find and Replace")
        }
        ToolbarItem {
            Button { isOpeningFile = true } label: {
                Label("Open Markdown File", systemImage: "doc")
            }
            .help("Open Markdown File")
        }
        ToolbarItem {
            Button(action: saveDocument) {
                Label("Save", systemImage: "square.and.arrow.down")
            }
            .help("Save Markdown File")
        }
    }

    @ViewBuilder private var editorContent: some View {
        switch mode {
        case .split:
            HSplitView {
                sourcePane.frame(minWidth: 280)
                previewPane.frame(minWidth: 280)
            }
        case .edit:
            sourcePane
        case .read:
            previewPane
        }
    }

    private var sourcePane: some View {
        MarkdownSourcePane(markdown: $document.markdown, editor: editor) { urls, range in
            imageImporter.add(urls, at: range, editor: editor)
        }
            .markdownTheme(.dark)
            .environment(\.colorScheme, .dark)
    }

    private var previewPane: some View {
        MarkdownPreviewPane(index: documentIndex, theme: theme, target: previewTarget, documentURL: fileURL) { anchor in
            guard let heading = documentIndex.heading(forAnchor: anchor) else { return false }
            navigate(heading)
            return true
        }
            .markdownTheme(theme)
            .environment(\.colorScheme, darkPreview ? .dark : .light)
    }

    private func navigate(_ heading: MarkdownOutlineHeading) {
        guard documentIndex.source == indexSource else { return }
        sourceOffset = heading.id
        previewTarget = MarkdownPreviewTarget(blockID: heading.blockID)
        editor.navigate(toUTF16Offset: heading.id, focus: mode != .read)
    }

    private func updatePreviewPosition(force: Bool = false) {
        guard followSelection, mode == .split, documentIndex.source == indexSource,
              let block = documentIndex.block(atUTF16Offset: sourceOffset) else { return }
        previewTarget = .following(blockID: block.id, previous: previewTarget, force: force)
    }

    private func showFind(replace: Bool) {
        if mode == .read { mode = .split }
        editor.find(replace: replace)
    }

    private static var openableContentTypes: [UTType] {
        MarkdownEditorDocument.readableContentTypes
    }

    private var alertTitle: String {
        if openErrorMessage != nil { return "Could Not Open File" }
        if imageImporter.errorMessage != nil { return "Could Not Add Image" }
        return "Image Resources"
    }

    private func documentURLChanged(from previous: URL?, to current: URL?) {
        imageImporter.documentURL = current
        guard let previous, let current,
              previous.deletingLastPathComponent() != current.deletingLastPathComponent() else { return }
        // Save As may finish while a recently inserted image is still being indexed.
        let index = documentIndex.source == indexSource ? documentIndex : MarkdownDocumentIndex(document.markdown)
        guard index.blocks.contains(where: { block in
            if case .image(let image) = block.content { return image.isRelative }
            return false
        }) else { return }
        resourceNotice = "Images now resolve from the new document folder. Copy the assets folder alongside the document if needed; image files have not been moved."
    }

    private var openErrorBinding: Binding<Bool> {
        Binding(
            get: { openErrorMessage != nil || imageImporter.errorMessage != nil || resourceNotice != nil },
            set: { isPresented in
                if !isPresented {
                    openErrorMessage = nil
                    imageImporter.errorMessage = nil
                    resourceNotice = nil
                }
            }
        )
    }

    private func openFile(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            if let url = urls.first { openFile(at: url) }
        case .failure(let error):
            openErrorMessage = error.localizedDescription
        }
    }

    private func openFile(at url: URL, inWorkspace: Bool = false) {
        let source = inWorkspace ? NSApp.keyWindow : nil
        let documents = NSDocumentController.shared
        let alreadyOpen = documents.document(for: url) != nil
        Task { @MainActor in
            do {
                try await openDocument(at: url)
                // Group only newly opened documents. Never move an existing window or replace its buffer.
                guard !alreadyOpen, let source, source.isVisible, source.tabbingMode != .disallowed,
                      let target = documents.document(for: url)?.windowControllers.first?.window,
                      target !== source, target.tabbingMode != .disallowed, target.tabGroup == nil
                else { return }
                source.addTabbedWindow(target, ordered: .above)
                target.makeKeyAndOrderFront(nil)
            } catch {
                openErrorMessage = error.localizedDescription
            }
        }
    }

    private func saveDocument() {
        NSApp.sendAction(#selector(NSDocument.save(_:)), to: nil, from: nil)
    }
}

private struct MarkdownSourcePane: View {
    @Binding var markdown: String
    let editor: MarkdownNativeEditorController
    let onImageDrop: ([URL], NSRange) -> Bool
    @Environment(\.markdownTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PaneHeader(title: "Source", systemImage: "square.and.pencil", theme: theme)

            MarkdownNativeEditor(text: $markdown, controller: editor, theme: theme, onImageDrop: onImageDrop)
        }
    }
}

private enum EditorMode: Hashable {
    case edit, split, read
}

private struct MarkdownStatisticsBar: View {
    let markdown: String
    let workspace: MarkdownWorkspace
    @State private var statistics = MarkdownTextStatistics("")

    var body: some View {
        HStack(spacing: 16) {
            Button("Terminal", systemImage: "terminal", action: workspace.toggleTerminal)
                .buttonStyle(.borderless)
                .labelStyle(.iconOnly)
                .foregroundStyle(workspace.terminal == nil ? Color.secondary : Color.accentColor)
                .font(.system(size: 14))
                .frame(width: 24, height: 24)
                .help(workspace.terminal?.isVisible == true ? "Hide Terminal" : "Show Terminal")
                .accessibilityIdentifier("editor.toggleTerminal")
            Spacer(minLength: 0)
            Text("\(statistics.words) words")
            Text("\(statistics.characters) characters")
            Text("\(statistics.lines) lines")
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .frame(height: 28)
        .accessibilityIdentifier("editor.statistics")
        .task(id: markdown) {
            do {
                try await Task.sleep(for: .milliseconds(150))
                statistics = MarkdownTextStatistics(markdown)
            } catch { }
        }
    }
}

private struct PaneHeader: View {
    let title: String
    let systemImage: String
    var theme: MarkdownTheme = .light

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.headline)
            .foregroundStyle(theme.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(theme.editorHeaderBackground)
    }
}

#Preview {
    MarkdownEditorView(document: .constant(MarkdownEditorDocument()), workspace: MarkdownWorkspace())
}
#endif
