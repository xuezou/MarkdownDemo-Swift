#if os(macOS)
import Foundation
import Observation

@MainActor
@Observable
final class MarkdownWorkspace {
    enum Section { case files, outline }

    struct Entry: Identifiable, Sendable {
        let url: URL
        let isDirectory: Bool
        var id: URL { url }
    }

    var section = Section.outline
    var showsSidebar = true
    var activeEditorID: UUID?
    private(set) var terminal: MarkdownTerminalSession?
    private(set) var rootURL: URL?
    private(set) var expanded: Set<URL> = []
    private(set) var listings: [URL: Result<[Entry], Error>] = [:]
    private(set) var revision = UUID()
    @ObservationIgnored private var reads: [URL: Task<[Entry], Error>] = [:]
    private var hasScopedAccess = false

    func setFolder(_ folder: URL?, confirmEnd: () -> Bool = { false }) {
        if folder != rootURL, !endTerminal(confirm: confirmEnd) { return }
        if hasScopedAccess { rootURL?.stopAccessingSecurityScopedResource() }
        hasScopedAccess = folder?.startAccessingSecurityScopedResource() ?? false
        rootURL = folder
        section = folder == nil ? .outline : .files
        showsSidebar = true
        expanded.removeAll()
        refresh()
    }

    func startTerminal(environment: [String: String] = ProcessInfo.processInfo.environment) {
        guard let rootURL else { return }
        if let terminal, terminal.status == .running {
            terminal.isVisible = true
            return
        }
        terminal = MarkdownTerminalSession(directory: rootURL, environment: environment)
    }

    @discardableResult
    func endTerminal(confirm: () -> Bool) -> Bool {
        guard let terminal else { return true }
        guard terminal.status != .running || confirm() else { return false }
        terminal.end()
        self.terminal = nil
        return true
    }

    func refresh() {
        for read in reads.values { read.cancel() }
        reads.removeAll()
        revision = UUID()
        listings.removeAll()
    }

    func setExpanded(_ isExpanded: Bool, for directory: URL) {
        if isExpanded {
            expanded.insert(directory)
        } else {
            expanded.remove(directory)
        }
    }

    func load(_ directory: URL) async {
        guard !Task.isCancelled, listings[directory] == nil,
              directory == rootURL || expanded.contains(directory) else { return }
        // Document windows share one read. Refresh invalidates even a late result for the same URL.
        let read = reads[directory] ?? Task { try await Self.readDirectory(directory) }
        reads[directory] = read
        let result = await read.result
        guard reads[directory] == read else { return }
        reads[directory] = nil
        listings[directory] = result
    }

    @concurrent
    nonisolated private static func readDirectory(_ directory: URL) async throws -> [Entry] {
        try Task.checkCancellation()
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey, .isRegularFileKey, .isPackageKey, .isSymbolicLinkKey, .isAliasFileKey
        ]
        let urls = try FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles
        )
        let entries = try urls.compactMap { url -> Entry? in
            try Task.checkCancellation()
            guard let values = try? url.resourceValues(forKeys: keys),
                  values.isSymbolicLink != true, values.isAliasFile != true, values.isPackage != true
            else { return nil }
            if values.isDirectory == true { return Entry(url: url, isDirectory: true) }
            guard values.isRegularFile == true, ["md", "markdown"].contains(url.pathExtension.lowercased())
            else { return nil }
            return Entry(url: url, isDirectory: false)
        }
        return entries.sorted {
            if $0.isDirectory != $1.isDirectory { return $0.isDirectory }
            return $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending
        }
    }
}
#endif
