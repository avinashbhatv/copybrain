import AppKit
import Carbon.HIToolbox

// MARK: - Global Hotkey Manager

/// Registers and manages the global hotkey (Shift+Cmd+V) using Carbon Event APIs.
/// Carbon is still the most reliable way to register system-wide hotkeys on macOS.
final class HotkeyManager {

    static let shared = HotkeyManager()

    private var hotkeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?

    /// Callback when hotkey is pressed
    var onHotkeyPressed: (() -> Void)?

    private init() {}

    /// Register the global hotkey (user-configurable, default Shift+Cmd+V). Safe to call again to change it.
    @discardableResult
    func register(_ combo: HotkeyCombo = AppPreferences.shared.hotkey) -> Bool {
        unregister()
        let modifiers = combo.modifiers
        let keyCode = combo.keyCode

        var hotKeyID = EventHotKeyID()
        hotKeyID.signature = OSType(0x43504252) // "CPBR" in hex (CopyBrain)
        hotKeyID.id = 1

        // Install event handler
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))

        let handler: EventHandlerUPP = { _, event, _ -> OSStatus in
            HotkeyManager.shared.onHotkeyPressed?()
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            handler,
            1,
            &eventType,
            nil,
            &eventHandler
        )

        // Register the hotkey
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotkeyRef
        )

        if status != noErr {
            print("⚠️ CopyBrain: Failed to register hotkey \(combo.displayString). Status: \(status)")
        } else {
            print("✅ CopyBrain: Global hotkey \(combo.displayString) registered successfully")
        }
        return status == noErr
    }

    /// Unregister the hotkey
    func unregister() {
        if let ref = hotkeyRef {
            UnregisterEventHotKey(ref)
            hotkeyRef = nil
        }
        if let handler = eventHandler {
            RemoveEventHandler(handler)
            eventHandler = nil
        }
    }

    deinit {
        unregister()
    }
}
