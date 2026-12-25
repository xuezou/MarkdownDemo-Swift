# Mano 0.0.5 Workspace Terminal

First milestone: one interactive shell shared by the macOS workspace. No AI provider, automatic command execution, or iPhone changes.

- [x] Link SwiftTerm on macOS only. Keep the 0.0.4 download and the existing Markdown dependency.
- [x] Start a PTY only on explicit request. Use the workspace folder as the working directory, not interpolated shell input.
- [x] Offer a resizable terminal panel with a shortcut. Preserve it across document switches and hiding. Distinguish hiding from ending the shell.
- [x] Verify real PTY interaction and lifecycle, run the macOS unit suite and compile the iPhone app and tests. Leave visual validation to the user.

## Verification

- macOS: 75 unit tests passed. Six terminal tests cover a missing folder, literal paths and exit/restart, session continuity and cancellation, PTY resize, foreground interruption, and child cleanup.
- iPhone: app and test targets compiled with the standard build workflow. No simulator or screenshot tests.
- The macOS command-line verification used a per-invocation plugin validation exception for the reviewed SwiftTerm 1.99.6 plugin. Normal macOS builds require enabling SwiftTermBuildInfoPlugin in Xcode. No global setting or release script changed.
- Manual checks: show/hide and focus, drag sizing, document tabs and separate windows, Chinese input, copy and paste, and a locally installed interactive CLI. Packaging and publication are separate steps.
