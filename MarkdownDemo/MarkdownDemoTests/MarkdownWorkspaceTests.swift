#if os(macOS)
import Foundation
import Testing
@testable import MarkdownDemo

@MainActor
struct MarkdownWorkspaceTests {
    private let manager = FileManager.default

    private func temporaryFolder() throws -> URL {
        try manager.url(for: .itemReplacementDirectory, in: .userDomainMask,
                        appropriateFor: manager.temporaryDirectory, create: true)
    }

    @Test func listsOnlyVisibleFoldersAndMarkdownInFinderOrder() async throws {
        let root = try temporaryFolder()
        defer { try? manager.removeItem(at: root) }
        for name in ["资料", ".git", "Example.app"] {
            try manager.createDirectory(at: root.appendingPathComponent(name), withIntermediateDirectories: false)
        }
        for name in ["note10.MD", "note2.markdown", ".secret.md", "readme.txt", "资料/示例.md"] {
            try Data().write(to: root.appendingPathComponent(name))
        }
        try manager.createSymbolicLink(at: root.appendingPathComponent("loop"), withDestinationURL: root)
        try manager.createSymbolicLink(at: root.appendingPathComponent("link.md"),
                                       withDestinationURL: root.appendingPathComponent("note10.MD"))

        let workspace = MarkdownWorkspace()
        workspace.setFolder(root)
        await workspace.load(root)
        let items = try #require(workspace.listings[root]).get()
        #expect(items.map(\.url.lastPathComponent) == ["资料", "note2.markdown", "note10.MD"])
        #expect(items.map(\.isDirectory) == [true, false, false])
        let child = try #require(items.first?.url)
        await workspace.load(child)
        #expect(workspace.listings[child] == nil)
        workspace.setExpanded(true, for: child)
        await workspace.load(child)
        let nested = try #require(workspace.listings[child]).get()
        #expect(nested.map(\.url.lastPathComponent) == ["示例.md"])
    }

    @Test func documentWindowsShareTheListingUntilRefresh() async throws {
        let root = try temporaryFolder()
        defer { try? manager.removeItem(at: root) }
        let workspace = MarkdownWorkspace()
        workspace.setFolder(root)
        let otherWindow = Task { await workspace.load(root) }
        await workspace.load(root)
        await otherWindow.value
        try Data().write(to: root.appendingPathComponent("added.md"))
        await workspace.load(root)
        let cached = try #require(workspace.listings[root]).get()
        #expect(cached.isEmpty)
        workspace.refresh()
        await workspace.load(root)
        let refreshed = try #require(workspace.listings[root]).get()
        #expect(refreshed.map(\.url.lastPathComponent) == ["added.md"])
    }

    @Test func refreshPreservesExpansionAndRecoversFromMissingDirectory() async throws {
        let root = try temporaryFolder()
        defer { try? manager.removeItem(at: root) }
        let child = root.appendingPathComponent("Notes", isDirectory: true)
        try manager.createDirectory(at: child, withIntermediateDirectories: false)
        let workspace = MarkdownWorkspace()
        workspace.setFolder(root)
        workspace.setExpanded(true, for: child)
        await workspace.load(child)
        let empty = try #require(workspace.listings[child]).get()
        #expect(empty.isEmpty)

        try manager.removeItem(at: child)
        workspace.showsSidebar = false
        workspace.refresh()
        #expect(workspace.expanded.contains(child))
        #expect(!workspace.showsSidebar)
        await workspace.load(child)
        let missing = try #require(workspace.listings[child])
        #expect(throws: CocoaError.self) { try missing.get() }

        try manager.createDirectory(at: child, withIntermediateDirectories: false)
        try Data().write(to: child.appendingPathComponent("new.md"))
        workspace.refresh()
        await workspace.load(child)
        let reloaded = try #require(workspace.listings[child]).get()
        #expect(reloaded.map(\.url.lastPathComponent) == ["new.md"])
    }

    @Test func changingOrClosingFolderDiscardsOldNavigationAndCancelledLoads() async throws {
        let first = try temporaryFolder()
        defer { try? manager.removeItem(at: first) }
        let second = try temporaryFolder()
        defer { try? manager.removeItem(at: second) }
        let workspace = MarkdownWorkspace()
        workspace.setFolder(first)
        let cancelled = Task { await workspace.load(first) }
        cancelled.cancel()
        await cancelled.value
        #expect(workspace.listings.isEmpty)

        workspace.setExpanded(true, for: first.appendingPathComponent("Notes"))
        workspace.section = .outline
        workspace.showsSidebar = false
        let change = Task { workspace.setFolder(second) }
        await workspace.load(first)
        await change.value
        #expect(workspace.rootURL == second)
        #expect(workspace.section == .files)
        #expect(workspace.showsSidebar)
        #expect(workspace.expanded.isEmpty)
        #expect(workspace.listings[first] == nil)
        await workspace.load(second)
        #expect(workspace.listings[second] != nil)

        workspace.setFolder(nil)
        #expect(workspace.rootURL == nil)
        #expect(workspace.section == .outline)
        #expect(workspace.listings.isEmpty)
    }
}
#endif
