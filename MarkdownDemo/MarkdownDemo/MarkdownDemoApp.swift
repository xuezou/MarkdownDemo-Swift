//
//  MarkdownDemoApp.swift
//  MarkdownDemo
//
//  Created by 曹凯 on 2026/5/21.
//

import SwiftUI

@main
struct MarkdownDemoApp: App {
    #if os(macOS)
    @State private var workspace = MarkdownWorkspace()
    #endif

    var body: some Scene {
        #if os(macOS)
        DocumentGroup(newDocument: MarkdownEditorDocument()) { file in
            MarkdownThemeRoot {
                MarkdownEditorView(document: file.$document, fileURL: file.fileURL, workspace: workspace)
            }
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("Open Folder...", action: workspace.chooseFolder)
                    .keyboardShortcut("o", modifiers: [.command, .shift])
                Button("Close Folder", action: workspace.closeFolder)
                    .disabled(workspace.rootURL == nil)
            }
            CommandMenu("Terminal") {
                Button(workspace.terminal?.isVisible == true ? "Hide Terminal" : "Show Terminal",
                       action: workspace.toggleTerminal)
                    .keyboardShortcut("`", modifiers: .control)
                    .disabled(workspace.activeEditorID == nil)
                Button("End Session...") {
                    workspace.endTerminal(confirm: workspace.confirmEndTerminal)
                }
                .disabled(workspace.terminal == nil)
            }
        }
        #else
        WindowGroup {
            MarkdownThemeRoot {
                ContentView()
            }
        }
        #endif
    }
}

/// 根据系统外观（浅色/深色）注入对应 Markdown 主题
private struct MarkdownThemeRoot<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        content
            .markdownTheme(colorScheme == .dark ? .dark : .light)
    }
}
