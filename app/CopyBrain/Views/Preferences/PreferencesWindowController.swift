import AppKit
import SwiftUI

// MARK: - PreferencesWindowController

/// Manages the Preferences window as a standalone NSWindow.
final class PreferencesWindowController {

    static let shared = PreferencesWindowController()

    private var window: NSWindow?

    private init() {}

    func show() {
        if let window = window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let preferencesView = PreferencesView()
        let hostingController = NSHostingController(rootView: preferencesView)
        hostingController.sizingOptions = []

        let window = NSWindow(contentViewController: hostingController)
        window.title = "CopyBrain Preferences"
        window.appearance = AppPreferences.shared.appearance.nsAppearance
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setContentSize(NSSize(width: 560, height: 560))
        window.center()
        window.isReleasedWhenClosed = false

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        self.window = window
    }
}
