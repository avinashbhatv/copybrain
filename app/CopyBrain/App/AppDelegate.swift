import AppKit
import SwiftUI

// MARK: - AppDelegate

/// Main application delegate for CopyBrain.
/// Manages the menu bar item, global hotkey, and app lifecycle.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem: NSStatusItem!
    private var clipboardViewModel: ClipboardViewModel!
    private var store: SQLiteClipboardStore!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Only one CopyBrain per user: two copies would both record every copy (duplicates).
        if let bundleId = Bundle.main.bundleIdentifier {
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId)
                .filter { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
            if let running = others.first {
                running.activate()
                NSApp.terminate(nil)
                return
            }
        }

        // Apply saved light/dark theme
        AppPreferences.shared.applyAppearance()

        // Initialize storage
        do {
            store = try SQLiteClipboardStore()
        } catch {
            print("❌ CopyBrain: Failed to initialize storage: \(error)")
            // Fallback to in-memory
            store = try? SQLiteClipboardStore(inMemory: true)
        }

        // Initialize ViewModel
        clipboardViewModel = ClipboardViewModel(store: store)
        ShareService.shared.configure(store: store) { [weak self] in self?.clipboardViewModel.loadItems() }

        // Setup menu bar
        setupMenuBar()

        // Register global hotkey
        setupHotkey()

        // Prompt for Accessibility permission ONCE on launch if not granted
        let hasPerm = AXIsProcessTrusted()
        cbLog("🔐 Accessibility permission on launch: \(hasPerm)")
        if !hasPerm {
            cbLog("⚠️ Accessibility permission not granted. Prompting user...")
            PasteService.resetStaleAccessibilityEntry()
            PasteService.requestAccessibilityPermission()
        }

        // Clear history if "keep between restarts" is disabled
        if !AppPreferences.shared.keepHistoryBetweenRestarts {
            clipboardViewModel.clearHistory()
        }

        cbLog("✅ CopyBrain launched successfully!")
    }

    func applicationWillTerminate(_ notification: Notification) {
        clipboardViewModel.stopMonitoring()
        HotkeyManager.shared.unregister()
    }

    // MARK: - Menu Bar

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            button.image = BrandIcon.menuBarImage()
            button.image?.size = NSSize(width: 18, height: 18)
            button.image?.isTemplate = true
            button.toolTip = "CopyBrain — Clipboard Manager"
        }

        let menu = NSMenu()

        let openItem = NSMenuItem(title: "Open CopyBrain", action: #selector(openPopup), keyEquivalent: "")
        openItem.target = self
        openMenuItem = openItem
        applyHotkeyToMenu()
        menu.addItem(openItem)

        menu.addItem(NSMenuItem.separator())

        let snippetsItem = NSMenuItem(title: "Snippets", action: nil, keyEquivalent: "")
        let snippetsMenu = NSMenu()
        snippetsItem.submenu = snippetsMenu
        menu.addItem(snippetsItem)

        let favoritesItem = NSMenuItem(title: "Favorites", action: nil, keyEquivalent: "")
        let favoritesMenu = NSMenu()
        favoritesItem.submenu = favoritesMenu
        menu.addItem(favoritesItem)

        menu.addItem(NSMenuItem.separator())

        let prefsItem = NSMenuItem(title: "Preferences…", action: #selector(openPreferences), keyEquivalent: ",")
        prefsItem.target = self
        menu.addItem(prefsItem)

        let helpItem = NSMenuItem(title: "Help & README", action: #selector(openHelp), keyEquivalent: "")
        helpItem.target = self
        menu.addItem(helpItem)

        let clearItem = NSMenuItem(title: "Clear History", action: #selector(clearHistory), keyEquivalent: "")
        clearItem.target = self
        menu.addItem(clearItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "Quit CopyBrain", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        menu.delegate = self
        statusItem.menu = menu
    }

    // MARK: - Hotkey

    private func setupHotkey() {
        HotkeyManager.shared.onHotkeyPressed = { [weak self] in
            // Carbon hotkey events fire on the main thread.
            // Capture the previous app IMMEDIATELY — before any async dispatch
            // that might change the frontmost app.
            let frontApp = NSWorkspace.shared.frontmostApplication
            cbLog("🔑 Hotkey pressed! Front app right now: \(frontApp?.localizedName ?? "nil") (\(frontApp?.bundleIdentifier ?? "nil"))")
            
            DispatchQueue.main.async {
                PopupWindowController.shared.capturePreviousApp()
                self?.togglePopup()
            }
        }
        if !HotkeyManager.shared.register() { lastGoodHotkey = nil } else { lastGoodHotkey = AppPreferences.shared.hotkey }
        NotificationCenter.default.addObserver(forName: .hotkeyChanged, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            if HotkeyManager.shared.register() {
                self.lastGoodHotkey = AppPreferences.shared.hotkey
                self.applyHotkeyToMenu()
            } else if let good = self.lastGoodHotkey, good != AppPreferences.shared.hotkey {
                // Shortcut is taken: go back to the last one that worked.
                AppPreferences.shared.hotkey = good
                NotificationCenter.default.post(name: .hotkeyRejected, object: nil)
            }
        }
    }

    private var openMenuItem: NSMenuItem?
    private var lastGoodHotkey: HotkeyCombo?

    /// Show the current shortcut next to "Open CopyBrain" in the menu-bar menu.
    private func applyHotkeyToMenu() {
        let combo = AppPreferences.shared.hotkey
        openMenuItem?.keyEquivalent = combo.menuKeyEquivalent
        openMenuItem?.keyEquivalentModifierMask = combo.nsModifiers
    }

    // MARK: - Actions

    @objc private func openPopup() {
        PopupWindowController.shared.capturePreviousApp()
        togglePopup()
    }

    private func togglePopup() {
        if PopupWindowController.shared.isVisible {
            PopupWindowController.shared.dismiss()
        } else {
            PopupWindowController.shared.show(viewModel: clipboardViewModel)
        }
    }

    @objc private func openHelp() {
        guard let readme = Bundle.main.url(forResource: "README", withExtension: "md") else { return }
        // Open in TextEdit explicitly: many Macs have no default app for .md files.
        let textEdit = URL(fileURLWithPath: "/System/Applications/TextEdit.app")
        NSWorkspace.shared.open([readme], withApplicationAt: textEdit, configuration: NSWorkspace.OpenConfiguration())
    }

    @objc private func openPreferences() {
        PreferencesWindowController.shared.show()
    }

    @objc private func clearHistory() {
        let alert = NSAlert()
        alert.messageText = "Clear Clipboard History?"
        alert.informativeText = "This will remove all clipboard history except favorites and pinned items."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Clear")
        alert.addButton(withTitle: "Cancel")

        if alert.runModal() == .alertFirstButtonReturn {
            clipboardViewModel.clearHistory()
        }
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }

    @objc private func pasteSnippet(_ sender: NSMenuItem) { pasteMenuItem(sender) }

    @objc private func pasteFavorite(_ sender: NSMenuItem) { pasteMenuItem(sender) }

    /// Menu entries carry the item id so variables, sensitive handling and Touch ID apply.
    private func pasteMenuItem(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let item = (clipboardViewModel.snippets + clipboardViewModel.favorites).first(where: { $0.id == id }) else { return }
        PasteService.shared.pasteItem(item)
    }
}

// MARK: - NSMenuDelegate

extension AppDelegate: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        if let snippetsItem = menu.item(withTitle: "Snippets"),
           let snippetsMenu = snippetsItem.submenu {
            snippetsMenu.removeAllItems()
            for snippet in clipboardViewModel.snippets {
                let item = NSMenuItem(
                    title: snippet.snippetName ?? snippet.preview,
                    action: #selector(pasteSnippet(_:)),
                    keyEquivalent: ""
                )
                item.target = self
                item.representedObject = snippet.id
                item.toolTip = snippet.isSensitive ? nil : snippet.content
                snippetsMenu.addItem(item)
            }
            if snippetsMenu.items.isEmpty {
                let emptyItem = NSMenuItem(title: "No snippets saved", action: nil, keyEquivalent: "")
                emptyItem.isEnabled = false
                snippetsMenu.addItem(emptyItem)
            }
        }

        if let favoritesItem = menu.item(withTitle: "Favorites"),
           let favoritesMenu = favoritesItem.submenu {
            favoritesMenu.removeAllItems()
            for fav in clipboardViewModel.favorites {
                let item = NSMenuItem(
                    title: fav.snippetName ?? fav.preview,
                    action: #selector(pasteFavorite(_:)),
                    keyEquivalent: ""
                )
                item.target = self
                item.representedObject = fav.id
                item.toolTip = fav.isSensitive ? nil : fav.content
                favoritesMenu.addItem(item)
            }
            if favoritesMenu.items.isEmpty {
                let emptyItem = NSMenuItem(title: "No favorites yet", action: nil, keyEquivalent: "")
                emptyItem.isEnabled = false
                favoritesMenu.addItem(emptyItem)
            }
        }
    }
}
