import SwiftUI

// MARK: - CopyBrain App Entry Point

/// CopyBrain — Your clipboard, secured and supercharged.
/// A lightweight menubar clipboard manager for macOS by Avinash Bhat.
@main
struct CopyBrainApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // MenuBar-only app — no main window
        Settings {
            PreferencesView()
        }
    }
}
