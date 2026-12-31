import AppKit
import LocalAuthentication

// MARK: - PasteService

/// Handles pasting content into the previously active application.
/// Puts content on the pasteboard and simulates Cmd+V.
/// Supports both text and image pasting.
final class PasteService {

    static let shared = PasteService()

    private init() {}

    // MARK: - Snippet variables, sensitive items

    private static let concealedType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")

    /// Text to paste for an item. Snippets and mappings get their {{variables}} filled in.
    static func resolvedText(for item: ClipboardItem) -> String {
        guard item.snippetName != nil || item.isMapping else { return item.content }
        return TemplateExpander.expand(item.content, clipboard: currentClipboardText())
    }

    /// Current clipboard text for {{clipboard}} (nothing if another app marked it concealed).
    static func currentClipboardText() -> String? {
        let pb = NSPasteboard.general
        if pb.types?.contains(concealedType) == true { return nil }
        return pb.string(forType: .string)
    }

    /// Puts text on the pasteboard. Sensitive text is flagged concealed (so clipboard tools skip it,
    /// including CopyBrain's own history) and cleared after the configured delay if nothing else was copied.
    static func writeText(_ text: String, sensitive: Bool) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        guard sensitive else { return }
        pb.setString("", forType: concealedType)

        let seconds = AppPreferences.shared.sensitiveClearSeconds
        guard seconds > 0 else { return }
        let changeCount = pb.changeCount
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(seconds)) {
            if NSPasteboard.general.changeCount == changeCount { NSPasteboard.general.clearContents() }
        }
    }

    /// Asks for Touch ID / password when the item is sensitive and the preference is on.
    static func authorize(_ item: ClipboardItem, completion: @escaping (Bool) -> Void) {
        guard item.isSensitive, AppPreferences.shared.requireAuthForSensitive else { completion(true); return }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { completion(true); return }
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Paste a sensitive CopyBrain item") { ok, _ in
            DispatchQueue.main.async { completion(ok) }
        }
    }

    /// Paste the given text content into the frontmost app
    func paste(_ content: String, sensitive: Bool = false) {
        PasteService.writeText(content, sensitive: sensitive)

        // Small delay to let the previous app become active
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            PasteService.simulatePaste()
        }
    }

    /// Paste image data into the frontmost app
    func pasteImage(_ imageData: Data) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        if let image = NSImage(data: imageData) {
            pasteboard.writeObjects([image])
        } else {
            pasteboard.setData(imageData, forType: .png)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            PasteService.simulatePaste()
        }
    }

    /// Paste a ClipboardItem (handles both text and image)
    func pasteItem(_ item: ClipboardItem) {
        PasteService.authorize(item) { [self] allowed in
            guard allowed else { return }
            if item.isImage, let imageData = item.imageData {
                pasteImage(imageData)
            } else {
                paste(PasteService.resolvedText(for: item), sensitive: item.isSensitive)
            }
        }
    }

    /// Simulate Cmd+V keypress using CGEvent.
    /// Call this after the target app is active and content is on the pasteboard.
    static func simulatePaste() {
        let source = CGEventSource(stateID: .hidSystemState)
        cbLog("📋 simulatePaste: CGEventSource created: \(source != nil)")

        // Key code for V = 9
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)

        keyDown?.flags = .maskCommand
        keyUp?.flags = .maskCommand

        cbLog("📋 simulatePaste: keyDown=\(keyDown != nil), keyUp=\(keyUp != nil)")

        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)

        cbLog("📋 simulatePaste: CGEvents posted to .cghidEventTap")
    }

    /// Check if Accessibility permission is granted
    static var hasAccessibilityPermission: Bool {
        AXIsProcessTrusted()
    }

    /// Ad-hoc signed builds get a new code signature on every rebuild, so macOS can keep a
    /// stale "enabled" entry that no longer matches this binary. Clearing our own entry lets
    /// the system prompt re-add it cleanly. Only touches this app's entry.
    static func resetStaleAccessibilityEntry() {
        guard let bundleId = Bundle.main.bundleIdentifier else { return }
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        task.arguments = ["reset", "Accessibility", bundleId]
        try? task.run()
        task.waitUntilExit()
    }

    /// Prompt user for Accessibility permission
    static func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }
}
