# Mano 0.0.4 Folder Workspace

First milestone: open a local folder, browse Markdown files and switch documents on macOS.

- [x] List a single directory at a time off the main actor. Filter hidden items, packages, links and non-Markdown files. Test sorting, refresh, cancellation and folder changes.
- [x] Add File > Open Folder and a toolbar action. Share one workspace across document windows and switch the existing sidebar between Files and Outline.
- [x] Route file selection through DocumentGroup. Keep native document ownership of saves, undo, image paths and unsaved edits. Closing the folder must not close documents.
- [x] Run macOS unit tests and compile the iPhone demo and tests. Leave visual checks to the user.

The first milestone is the scope of 0.0.4. Session restoration and additional multi-file commands are separate decisions. Terminal support belongs to 0.0.5.

## Verification

- 69 macOS unit tests passed, including 4 workspace tests. iPhone app and test targets compiled; iOS tests were not executed.
- Manual checks pending: choose or cancel a folder with the sidebar hidden; open two Markdown files and switch back to an edited document; check native tab grouping, undo and save paths; close the folder with edits pending.
