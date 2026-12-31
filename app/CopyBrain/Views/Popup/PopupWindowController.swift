import AppKit
import SwiftUI

// MARK: - Debug Logger (writes to file so output is never buffered)

#if DEBUG
private let debugLogPath = NSHomeDirectory() + "/Library/Logs/CopyBrain-debug.log"
#endif

/// Debug logger. File logging is compiled out of release builds, and callers must
/// never pass clipboard contents (they may be passwords or tokens).
func cbLog(_ message: String) {
    #if DEBUG
    let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
    let line = "[\(timestamp)] \(message)\n"
    print(line, terminator: "")
    if let data = line.data(using: .utf8) {
        if let handle = FileHandle(forWritingAtPath: debugLogPath) {
            handle.seekToEndOfFile()
            handle.write(data)
            handle.closeFile()
        } else {
            FileManager.default.createFile(atPath: debugLogPath, contents: data, attributes: [.posixPermissions: 0o600])
        }
    }
    #endif
}

// MARK: - PopupWindowController

/// Manages the popup window lifecycle — showing near cursor, handling keyboard events, dismissing.
/// The window is draggable — user can grab the header area to move it around.
@MainActor
final class PopupWindowController {

    static let shared = PopupWindowController()

    private var window: NSWindow?
    private var viewModel: ClipboardViewModel?
    /// The app that was active BEFORE CopyBrain's popup opened.
    private var previousApp: NSRunningApplication?
    private var eventMonitor: Any?
    private var globalClickMonitor: Any?

    private init() {}

    /// Call this from the hotkey handler BEFORE showing the popup.
    /// Captures the currently active app so we can re-activate it after pasting.
    /// NOTE: This must be called on the main thread (Carbon hotkey events fire on main thread).
    func capturePreviousApp() {
        let frontApp = NSWorkspace.shared.frontmostApplication
        let myBundleId = Bundle.main.bundleIdentifier ?? "com.avinashbhat.copybrain"
        // Only capture if it's NOT CopyBrain itself
        if frontApp?.bundleIdentifier != myBundleId {
            previousApp = frontApp
            cbLog("🔍 Captured previous app: \(frontApp?.localizedName ?? "nil") (\(frontApp?.bundleIdentifier ?? "nil"))")
        } else {
            cbLog("🔍 Front app is CopyBrain, keeping previous: \(previousApp?.localizedName ?? "nil")")
        }
    }

    /// Show the popup window
    func show(viewModel: ClipboardViewModel) {
        self.viewModel = viewModel

        // Dismiss existing window if any
        dismiss()

        // Create the popup view
        let popupView = PopupView(
            viewModel: viewModel,
            onPasteItem: { [weak self] item in
                self?.dismissAndPasteItem(item)
            },
            onPasteTransformed: { [weak self] item, text in
                self?.dismissAndPasteItem(item, overrideText: text)
            },
            onDismiss: { [weak self] in
                self?.dismiss()
            }
        )

        let hostingView = NSHostingView(rootView: popupView)
        // The panel has a fixed size; don't let SwiftUI drive window min/max/ideal sizes,
        // which can trigger an AppKit constraint-update loop (NSException) on newer macOS.
        hostingView.sizingOptions = []

        let window = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 520),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.contentView = hostingView
        window.appearance = AppPreferences.shared.appearance.nsAppearance
        window.isOpaque = false
        window.backgroundColor = .clear
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.level = .floating
        window.hasShadow = true
        window.isReleasedWhenClosed = false

        positionWindow(window)

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        self.window = window

        setupKeyboardMonitor(viewModel: viewModel)
        setupClickOutsideMonitor()
    }

    /// Dismiss the popup and auto-paste the currently selected item.
    func dismissAndPaste() {
        guard let viewModel = viewModel else {
            dismiss()
            return
        }

        let selectedItem: ClipboardItem?
        if !viewModel.filteredItems.isEmpty,
           viewModel.selectedIndex >= 0,
           viewModel.selectedIndex < viewModel.filteredItems.count {
            selectedItem = viewModel.filteredItems[viewModel.selectedIndex]
        } else {
            selectedItem = nil
        }

        guard let item = selectedItem else {
            dismiss()
            return
        }

        dismissAndPasteItem(item)
    }

    /// Dismiss and paste a specific item.
    func dismissAndPasteItem(_ item: ClipboardItem, overrideText: String? = nil) {
        PasteService.authorize(item) { [weak self] allowed in
            guard allowed else { return }
            self?.performPaste(item, overrideText: overrideText)
        }
    }

    private func performPaste(_ item: ClipboardItem, overrideText: String?) {
        let targetApp = previousApp
        cbLog("📋 Pasting to app: \(targetApp?.localizedName ?? "nil") (\(targetApp?.bundleIdentifier ?? "nil"))")
        cbLog("📋 Item type: \(item.contentType.rawValue)")

        // Dismiss the popup window first
        dismiss()

        // Put content on pasteboard
        if overrideText == nil, item.isImage, let imageData = item.imageData, let image = NSImage(data: imageData) {
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.writeObjects([image])
        } else {
            // Snippets and mappings get their {{variables}} filled in; sensitive text is concealed + auto-cleared
            PasteService.writeText(overrideText ?? PasteService.resolvedText(for: item), sensitive: item.isSensitive)
        }
        cbLog("📋 Content placed on pasteboard")

        // Activate the previous app and simulate Cmd+V
        // Use a nonisolated closure to avoid @MainActor issues with DispatchQueue
        let app = targetApp
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            if let app = app {
                cbLog("📋 Activating app: \(app.localizedName ?? "unknown")")
                app.activate(options: .activateIgnoringOtherApps)
            } else {
                cbLog("⚠️ No previous app to activate!")
            }

            // Give the app time to fully activate, then simulate Cmd+V
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                let hasPerm = AXIsProcessTrusted()
                cbLog("📋 Accessibility permission: \(hasPerm)")
                if hasPerm {
                    cbLog("📋 Simulating Cmd+V...")
                    PasteService.simulatePaste()
                    cbLog("📋 Cmd+V simulated!")
                } else {
                    cbLog("❌ No accessibility permission! Cannot simulate paste.")
                }
            }
        }
    }

    /// Dismiss the popup without pasting
    func dismiss() {
        window?.orderOut(nil)
        window = nil
        removeMonitors()
    }

    var isVisible: Bool {
        window?.isVisible ?? false
    }

    // MARK: - Positioning

    private func positionWindow(_ window: NSWindow) {
        let mouseLocation = NSEvent.mouseLocation
        let windowSize = window.frame.size

        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) }) ?? NSScreen.main!
        let screenFrame = screen.visibleFrame

        var x = mouseLocation.x - windowSize.width / 2
        var y = mouseLocation.y - windowSize.height / 2

        x = max(screenFrame.minX + 10, min(x, screenFrame.maxX - windowSize.width - 10))
        y = max(screenFrame.minY + 10, min(y, screenFrame.maxY - windowSize.height - 10))

        window.setFrameOrigin(NSPoint(x: x, y: y))
    }

    // MARK: - Event Monitors

    private static let numberKeyCodes: [UInt16: Int] = [
        18: 1, 19: 2, 20: 3, 21: 4, 23: 5, 22: 6, 26: 7, 28: 8, 25: 9
    ]

    private func setupKeyboardMonitor(viewModel: ClipboardViewModel) {
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard self?.window?.isVisible == true else { return event }

            if viewModel.isAssigningShortcut {
                if event.keyCode == 53 {
                    viewModel.cancelAssignShortcut()
                    return nil
                }
                if let number = PopupWindowController.numberKeyCodes[event.keyCode] {
                    viewModel.assignShortcut(number)
                    return nil
                }
                return nil
            }

            if viewModel.isShowingDiff {
                guard let diff = viewModel.diff, let anchor = viewModel.diffLeftItem else { return nil }
                let text: String?
                switch event.keyCode {
                case 53: viewModel.closeDiff(); return nil
                case 18: text = diff.left
                case 19: text = diff.right
                case 20: text = diff.mergedText
                case 21: text = diff.unifiedText
                default: text = nil
                }
                if let text {
                    viewModel.closeDiff()
                    self?.dismissAndPasteItem(anchor, overrideText: text)
                }
                return nil
            }

            if viewModel.isChoosingTransform {
                switch event.keyCode {
                case 53: viewModel.cancelTransform()
                case 126: viewModel.moveTransform(-1)
                case 125: viewModel.moveTransform(1)
                case 36:
                    if let source = viewModel.transformSource,
                       viewModel.transformOptions.indices.contains(viewModel.transformIndex) {
                        let text = viewModel.transformOptions[viewModel.transformIndex].output
                        viewModel.cancelTransform()
                        self?.dismissAndPasteItem(source, overrideText: text)
                    }
                default:
                    if let n = PopupWindowController.numberKeyCodes[event.keyCode],
                       let source = viewModel.transformSource,
                       viewModel.transformOptions.indices.contains(n - 1) {
                        let text = viewModel.transformOptions[n - 1].output
                        viewModel.cancelTransform()
                        self?.dismissAndPasteItem(source, overrideText: text)
                    }
                }
                return nil
            }

            if event.modifierFlags.contains(.command),
               let number = PopupWindowController.numberKeyCodes[event.keyCode] {
                do {
                    if let item = try viewModel.findShortcutItem(number) {
                        self?.dismissAndPasteItem(item)
                    }
                } catch {
                    cbLog("⚠️ Failed to find shortcut item: \(error)")
                }
                return nil
            }

            // ⌘D: mark / compare entries
            if event.modifierFlags.contains(.command), event.keyCode == 2 {
                viewModel.toggleCompareSelected()
                return nil
            }

            switch event.keyCode {
            case 53: // Escape
                if viewModel.diffBase != nil {
                    viewModel.cancelCompare()
                    return nil
                }
                self?.dismiss()
                return nil
            case 126: // Up arrow
                viewModel.moveSelectionUp()
                return nil
            case 125: // Down arrow
                viewModel.moveSelectionDown()
                return nil
            case 51, 117: // Delete / Forward delete
                // With text in the search field, let the key edit the text instead
                guard viewModel.searchQuery.isEmpty else { return event }
                viewModel.deleteSelectedItem()
                return nil
            case 36: // Return/Enter
                if event.modifierFlags.contains(.option) {
                    viewModel.beginTransform()
                    return nil
                }
                cbLog("📋 Enter key pressed, pasting selected item...")
                self?.dismissAndPaste()
                return nil
            default:
                return event
            }
        }
    }

    private func setupClickOutsideMonitor() {
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.dismiss()
        }
    }

    private func removeMonitors() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
        if let monitor = globalClickMonitor {
            NSEvent.removeMonitor(monitor)
            globalClickMonitor = nil
        }
    }
}
