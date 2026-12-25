#if os(macOS)
import AppKit
import Observation
import SwiftTerm

/// The workspace owns both the PTY and the scrollback, independently of document windows.
@MainActor
@Observable
final class MarkdownTerminalSession: LocalProcessTerminalViewDelegate {
    enum Status: Equatable {
        case running
        case exited(Int32?)
        case failed(String)
    }

    let directory: URL
    let shell: String
    let view = LocalProcessTerminalView(frame: NSRect(x: 0, y: 0, width: 760, height: 210))
    private let interaction = TerminalInteraction()
    private(set) var status = Status.running
    @ObservationIgnored var focusOnAttach = true
    var isVisible = true {
        didSet { if isVisible { focusOnAttach = true } }
    }

    init(directory: URL, environment: [String: String] = ProcessInfo.processInfo.environment) {
        self.directory = directory
        let loginShell = getpwuid(getuid()).map { String(cString: $0.pointee.pw_shell) }
        shell = [environment["SHELL"], loginShell].compactMap { $0 }.first {
            $0.hasPrefix("/") && FileManager.default.isExecutableFile(atPath: $0)
        } ?? "/bin/zsh"

        view.processDelegate = self
        view.terminalDelegate = interaction
        view.nativeBackgroundColor = NSColor(srgbRed: 0.10, green: 0.11, blue: 0.12, alpha: 1)
        view.nativeForegroundColor = NSColor(white: 0.92, alpha: 1)
        view.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        let path = directory.path
        guard directory.isFileURL, (try? directory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true,
              FileManager.default.isExecutableFile(atPath: path) else {
            status = .failed("Cannot access the workspace folder.")
            return
        }

        // A Finder-launched app has a minimal PATH. Let the login shell load the user's profile.
        let inherited = ["HOME", "USER", "LOGNAME", "PATH", "TMPDIR", "SSH_AUTH_SOCK"]
        var variables = environment.filter { inherited.contains($0.key) }
        variables["TERM"] = "xterm-256color"
        variables["COLORTERM"] = "truecolor"
        variables["TERM_PROGRAM"] = "Mano"
        variables["SHELL"] = shell
        variables["LANG"] = "en_US.UTF-8"

        // SwiftTerm's fork helper ignores chdir failure. Keep paths out of the script and
        // refuse to start the interactive shell if the folder disappeared after validation.
        view.startProcess(
            executable: "/bin/sh",
            args: ["-c", #"cd -P -- "$1" && exec "$2" -l"#, "Mano", path, shell],
            environment: variables.map { "\($0.key)=\($0.value)" }
        )
    }

    func end() {
        isVisible = false
        guard status == .running else { return }
        view.terminate()
    }

    func processTerminated(source: TerminalView, exitCode: Int32?) {
        status = .exited(exitCode)
    }

    func processFailedToStart(source: TerminalView, error: LocalProcessError) {
        status = .failed("Could not start the shell: \(error)")
    }

    func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}
    func setTerminalTitle(source: LocalProcessTerminalView, title: String) {}
    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
}

/// Forward input and geometry without giving terminal output access to the system clipboard.
@MainActor
private final class TerminalInteraction: TerminalViewDelegate {
    func send(source: TerminalView, data: ArraySlice<UInt8>) {
        (source as? LocalProcessTerminalView)?.send(source: source, data: data)
    }

    func sizeChanged(source: TerminalView, newCols: Int, newRows: Int) {
        (source as? LocalProcessTerminalView)?.sizeChanged(source: source, newCols: newCols, newRows: newRows)
    }

    func clipboardRead(source: TerminalView) -> Data? { nil }
    func clipboardCopy(source: TerminalView, content: Data) {}
    func setTerminalTitle(source: TerminalView, title: String) {}
    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
    func scrolled(source: TerminalView, position: Double) {}
    func rangeChanged(source: TerminalView, startY: Int, endY: Int) {}
}
#endif
