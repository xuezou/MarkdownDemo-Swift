#if os(macOS)
import SwiftUI
import SwiftTerm

struct MarkdownTerminalPanel: View {
    let workspace: MarkdownWorkspace
    let session: MarkdownTerminalSession

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Label(URL(fileURLWithPath: session.shell).lastPathComponent, systemImage: "terminal")
                    .labelStyle(.titleAndIcon)
                    .fontWeight(.medium)
                Text(session.directory.lastPathComponent)
                    .foregroundStyle(.secondary)
                    .truncationMode(.middle)
                    .help(session.directory.path)
                Spacer(minLength: 0)
                switch session.status {
                case .running:
                    EmptyView()
                case .exited(let code):
                    Text(code.map { "Exited (\($0))" } ?? "Terminated")
                        .foregroundStyle(.secondary)
                case .failed(let message):
                    Text(message).foregroundStyle(.red).help(message)
                }
                if session.status != .running {
                    Button("Restart", systemImage: "arrow.clockwise") {
                        workspace.startTerminal()
                    }
                    .help("Restart Terminal")
                }
                Button("End Session", systemImage: "trash") {
                    workspace.endTerminal(confirm: workspace.confirmEndTerminal)
                }
                .help("End Terminal Session")
                Button("Hide Terminal", systemImage: "chevron.down") {
                    session.isVisible = false
                }
                .help("Hide Terminal")
            }
            .lineLimit(1)
            .buttonStyle(.borderless)
            .labelStyle(.iconOnly)
            .font(.callout)
            .padding(.horizontal, 12)
            .frame(height: 32)
            TerminalSurface(session: session)
                .id(ObjectIdentifier(session))
                .padding(.leading, 8)
                .padding(.vertical, 6)
                .background(Color(nsColor: session.view.nativeBackgroundColor))
        }
        .accessibilityIdentifier("editor.terminal")
    }
}

private struct TerminalSurface: NSViewRepresentable {
    let session: MarkdownTerminalSession

    // Each document owns a different SwiftUI host. Only the terminal moves across tabs.
    func makeNSView(context: Context) -> Host {
        let host = Host(frame: session.view.frame)
        host.session = session
        session.view.autoresizingMask = [.width, .height]
        host.addSubview(session.view)
        return host
    }

    func updateNSView(_ host: Host, context: Context) {}

    final class Host: NSView {
        weak var session: MarkdownTerminalSession?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window, let session, session.view.superview === self, session.focusOnAttach else { return }
            session.focusOnAttach = !window.makeFirstResponder(session.view)
        }
    }
}
#endif
