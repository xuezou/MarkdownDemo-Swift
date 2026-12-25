#if os(macOS)
import AppKit
import SwiftUI

extension MarkdownWorkspace {
    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = rootURL
        panel.prompt = "Open Folder"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        setFolder(url, confirmEnd: confirmEndTerminal)
        if NSDocumentController.shared.documents.isEmpty {
            NSDocumentController.shared.newDocument(nil)
        }
    }

    func closeFolder() {
        setFolder(nil, confirmEnd: confirmEndTerminal)
    }

    func toggleTerminal() {
        if let terminal {
            terminal.isVisible.toggle()
        } else {
            if rootURL == nil { chooseFolder() }
            startTerminal()
        }
    }

    func confirmEndTerminal() -> Bool {
        let alert = NSAlert()
        alert.messageText = "End the workspace terminal?"
        alert.informativeText = "The shell and its running jobs may stop. The terminal history will be cleared."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "End Session").hasDestructiveAction = true
        return alert.runModal() == .alertSecondButtonReturn
    }
}

struct MarkdownWorkspaceView: View {
    let workspace: MarkdownWorkspace
    let currentURL: URL?
    let open: (URL) -> Void

    var body: some View {
        if let root = workspace.rootURL {
            HStack(spacing: 8) {
                Label(root.lastPathComponent, systemImage: "folder.fill")
                    .font(.headline)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(root.path)
                Spacer(minLength: 0)
                Button("Refresh", systemImage: "arrow.clockwise", action: workspace.refresh)
                    .labelStyle(.iconOnly)
                    .help("Refresh Files")
                Button("Close Folder", systemImage: "xmark", action: workspace.closeFolder)
                    .labelStyle(.iconOnly)
                    .help("Close Folder")
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 12)
            .frame(height: 34)
            List {
                WorkspaceDirectory(workspace: workspace, url: root, currentURL: currentURL, open: open)
            }
            .id(root)
            .listStyle(.sidebar)
            .accessibilityIdentifier("editor.files")
        } else {
            Button("Open Folder...", systemImage: "folder", action: workspace.chooseFolder)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct WorkspaceDirectory: View {
    let workspace: MarkdownWorkspace
    let url: URL
    let currentURL: URL?
    let open: (URL) -> Void

    var body: some View {
        switch workspace.listings[url] {
        case nil:
            ProgressView()
                .controlSize(.small)
                .task(id: workspace.revision) { await workspace.load(url) }
        case .failure(let error):
            Label("Cannot Read Folder", systemImage: "exclamationmark.triangle")
                .foregroundStyle(.secondary)
                .help(error.localizedDescription)
        case .success(let entries):
            if entries.isEmpty {
                Text("No Markdown Files")
                    .foregroundStyle(.secondary)
            }
            ForEach(entries) { entry in
                if entry.isDirectory {
                    folder(entry.url)
                } else {
                    let isCurrent = entry.url.standardizedFileURL == currentURL?.standardizedFileURL
                    Button { open(entry.url) } label: {
                        row(entry.url, icon: "doc.text")
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(isCurrent ? Color.accentColor.opacity(0.15) : .clear)
                    .accessibilityAddTraits(isCurrent ? .isSelected : [])
                }
            }
        }
    }

    private func folder(_ directory: URL) -> some View {
        let expanded = Binding(
            get: { workspace.expanded.contains(directory) },
            set: { workspace.setExpanded($0, for: directory) }
        )
        return DisclosureGroup(isExpanded: expanded) {
            if expanded.wrappedValue {
                WorkspaceDirectory(workspace: workspace, url: directory, currentURL: currentURL, open: open)
            }
        } label: {
            row(directory, icon: "folder")
                .onTapGesture { expanded.wrappedValue.toggle() }
        }
    }

    private func row(_ item: URL, icon: String) -> some View {
        Label(item.lastPathComponent, systemImage: icon)
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .help(item.path)
    }
}
#endif
