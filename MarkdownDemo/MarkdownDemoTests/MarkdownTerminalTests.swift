#if os(macOS)
import AppKit
import SwiftTerm
import Testing
@testable import MarkdownDemo

@MainActor
struct MarkdownTerminalTests {
    private let manager = FileManager.default

    private func temporaryFolder() throws -> URL {
        try manager.url(for: .itemReplacementDirectory, in: .userDomainMask,
                        appropriateFor: manager.temporaryDirectory, create: true)
    }

    private func environment(home: URL) -> [String: String] {
        ["SHELL": "/bin/zsh", "HOME": home.path, "PATH": "/usr/bin:/bin"]
    }

    private func waitUntil(
        _ session: MarkdownTerminalSession? = nil,
        sourceLocation: SourceLocation = #_sourceLocation,
        condition: () -> Bool
    ) async throws {
        let timeout = ContinuousClock.now + .seconds(5)
        while !condition(), ContinuousClock.now < timeout {
            try await Task.sleep(for: .milliseconds(20))
        }
        if !condition() {
            let output = session.map { String(decoding: $0.view.getBufferAsData(), as: UTF8.self) } ?? ""
            try #require(condition(), "Timed out: \(output.debugDescription)", sourceLocation: sourceLocation)
        }
    }

    @Test func missingWorkspaceNeverFallsBackToAnotherDirectory() throws {
        let root = try temporaryFolder()
        defer { try? manager.removeItem(at: root) }
        let workspace = MarkdownWorkspace()
        workspace.startTerminal(environment: environment(home: root))
        #expect(workspace.terminal == nil)
        workspace.setFolder(root.appendingPathComponent("removed", isDirectory: true))
        workspace.startTerminal(environment: environment(home: root))
        let session = try #require(workspace.terminal)
        guard case .failed = session.status else {
            Issue.record("An unavailable folder must not launch a shell")
            return
        }
        #expect(!session.view.process.running)
        workspace.setFolder(nil)
        #expect(workspace.terminal == nil)
    }

    @Test func shellHasPTYAndUsesLiteralFolderName() async throws {
        let home = try temporaryFolder()
        defer { try? manager.removeItem(at: home) }
        let root = home.appendingPathComponent("资料 ' $HOME; $(pwd)", isDirectory: true)
        try manager.createDirectory(at: root, withIntermediateDirectories: false)
        let workspace = MarkdownWorkspace()
        workspace.setFolder(root)
        #expect(workspace.terminal == nil)
        workspace.startTerminal(environment: environment(home: home))
        defer { workspace.endTerminal { true } }
        let session = try #require(workspace.terminal)
        session.view.send(txt: "[ -t 0 ] && [ -t 1 ] && printf 'pty:%s:%s\\n' \"$TERM\" \"${PWD##*/}\"\r")
        try await waitUntil(session) {
            let text = String(decoding: session.view.getBufferAsData(), as: UTF8.self)
            return text.contains("pty:xterm-256color:\(root.lastPathComponent)")
        }
        session.view.send(txt: "exit 7\r")
        try await waitUntil(session) { session.status != .running }
        #expect(session.status == .exited(7))
        #expect(workspace.terminal === session)

        workspace.startTerminal(environment: environment(home: home))
        let restarted = try #require(workspace.terminal)
        #expect(restarted !== session)
        #expect(restarted.view.process.running)
        restarted.view.send(txt: "test -t 0 && test -t 1; exit $?\r")
        try await waitUntil(restarted) { restarted.status != .running }
        #expect(restarted.status == .exited(0))
    }

    @Test func switchingDocumentsAndCancellingClosePreserveTheShell() async throws {
        let root = try temporaryFolder()
        defer { try? manager.removeItem(at: root) }
        let workspace = MarkdownWorkspace()
        workspace.setFolder(root)
        workspace.activeEditorID = UUID()
        workspace.startTerminal(environment: environment(home: root))
        defer { workspace.endTerminal { true } }
        let session = try #require(workspace.terminal)
        let pid = session.view.process.shellPid
        try #require(pid > 0)
        session.view.send(txt: "mano_test_value=kept\r")
        workspace.toggleTerminal()
        #expect(!session.isVisible)
        workspace.activeEditorID = UUID()
        workspace.refresh()
        workspace.setFolder(nil) { false }
        #expect(workspace.rootURL == root)
        #expect(!workspace.endTerminal { false })
        workspace.toggleTerminal()
        #expect(session.isVisible)
        #expect(workspace.terminal === session)
        #expect(session.view.process.shellPid == pid)
        session.view.send(txt: "echo restored:$mano_test_value\r")
        try await waitUntil(session) {
            String(decoding: session.view.getBufferAsData(), as: UTF8.self).contains("restored:kept")
        }
        session.view.send(txt: "exit\r")
        try await waitUntil(session) { session.status != .running }
        #expect(session.status == .exited(0))
    }

    @Test func resizingTheViewUpdatesThePTY() async throws {
        let root = try temporaryFolder()
        defer { try? manager.removeItem(at: root) }
        let session = MarkdownTerminalSession(directory: root, environment: environment(home: root))
        defer { session.end() }
        let original = session.view.terminalDimensions
        session.view.setFrameSize(NSSize(width: 560, height: 330))
        let resized = session.view.terminalDimensions
        #expect(resized.cols < original.cols)
        #expect(resized.rows > original.rows)
        session.view.send(txt: "echo size:$(stty size)\r")
        try await waitUntil(session) {
            String(decoding: session.view.getBufferAsData(), as: UTF8.self)
                .contains("size:\(resized.rows) \(resized.cols)")
        }
        session.view.send(txt: "exit 0\r")
        try await waitUntil(session) { session.status != .running }
        #expect(session.status == .exited(0))
    }

    @Test func controlCInterruptsTheForegroundJobAndLeavesTheShellUsable() async throws {
        let root = try temporaryFolder()
        defer { try? manager.removeItem(at: root) }
        let session = MarkdownTerminalSession(directory: root, environment: environment(home: root))
        defer { session.end() }
        session.view.send(txt: "/bin/sh -c 'echo ready:$TERM; exec /bin/sleep 8'\r")
        try await waitUntil(session) {
            String(decoding: session.view.getBufferAsData(), as: UTF8.self).contains("ready:xterm-256color")
        }
        session.view.send([0x03])
        session.view.send(txt: "echo interrupted:$?\r")
        try await waitUntil(session) {
            String(decoding: session.view.getBufferAsData(), as: UTF8.self).contains("interrupted:130")
        }
        session.view.send(txt: "exit 0\r")
        try await waitUntil(session) { session.status != .running }
        #expect(session.status == .exited(0))
    }

    @Test func confirmedFolderChangeReleasesTheOldShell() async throws {
        let root = try temporaryFolder()
        defer { try? manager.removeItem(at: root) }
        let child = root.appendingPathComponent("Other", isDirectory: true)
        try manager.createDirectory(at: child, withIntermediateDirectories: false)
        let workspace = MarkdownWorkspace()
        workspace.setFolder(root)
        workspace.startTerminal(environment: environment(home: root))
        let pid = try #require(workspace.terminal?.view.process.shellPid)
        try #require(pid > 0)
        workspace.setFolder(child) { true }
        #expect(workspace.terminal == nil)
        #expect(workspace.rootURL == child)
        try await waitUntil { kill(pid, 0) == -1 && errno == ESRCH }
    }
}
#endif
