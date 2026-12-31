import AppKit
import Carbon.HIToolbox

// MARK: - HotkeyCombo

/// A global shortcut: a Carbon key code plus Carbon modifier flags (cmdKey, shiftKey, optionKey, controlKey).
struct HotkeyCombo: Equatable {
    var keyCode: UInt32
    var modifiers: UInt32

    static let `default` = HotkeyCombo(keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(shiftKey | cmdKey))

    /// A global hotkey needs at least one of ⌘ ⌃ ⌥, otherwise it would hijack normal typing.
    var isValid: Bool { modifiers & UInt32(cmdKey | controlKey | optionKey) != 0 }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var m: UInt32 = 0
        if flags.contains(.command) { m |= UInt32(cmdKey) }
        if flags.contains(.shift) { m |= UInt32(shiftKey) }
        if flags.contains(.option) { m |= UInt32(optionKey) }
        if flags.contains(.control) { m |= UInt32(controlKey) }
        return m
    }

    var nsModifiers: NSEvent.ModifierFlags {
        var f: NSEvent.ModifierFlags = []
        if modifiers & UInt32(cmdKey) != 0 { f.insert(.command) }
        if modifiers & UInt32(shiftKey) != 0 { f.insert(.shift) }
        if modifiers & UInt32(optionKey) != 0 { f.insert(.option) }
        if modifiers & UInt32(controlKey) != 0 { f.insert(.control) }
        return f
    }

    private static let functionKeys: [Int: Int] = [
        kVK_F1: 1, kVK_F2: 2, kVK_F3: 3, kVK_F4: 4, kVK_F5: 5, kVK_F6: 6,
        kVK_F7: 7, kVK_F8: 8, kVK_F9: 9, kVK_F10: 10, kVK_F11: 11, kVK_F12: 12,
    ]

    /// Lower-case key name used both for display and as a menu key equivalent ("" if unsupported).
    var keyName: String {
        if let n = HotkeyCombo.functionKeys[Int(keyCode)] { return "F\(n)" }
        switch Int(keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Delete: return "⌫"
        case kVK_Escape: return "⎋"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        default: return HotkeyCombo.layoutCharacter(for: keyCode)
        }
    }

    /// Modifier glyphs in the standard macOS order: ⌃ ⌥ ⇧ ⌘.
    var modifierSymbols: String {
        var s = ""
        if modifiers & UInt32(controlKey) != 0 { s += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { s += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { s += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { s += "⌘" }
        return s
    }

    var displayString: String { modifierSymbols + keyName.uppercased() }

    /// Menu key equivalent, only for single printable characters.
    var menuKeyEquivalent: String {
        let k = keyName
        return k.count == 1 && k.unicodeScalars.allSatisfy({ $0.value > 32 && $0.value < 0xF700 }) ? k.lowercased() : ""
    }

    private static func layoutCharacter(for keyCode: UInt32) -> String {
        guard let src = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let ptr = TISGetInputSourceProperty(src, kTISPropertyUnicodeKeyLayoutData) else {
            return "Key\(keyCode)"
        }
        let data = Unmanaged<CFData>.fromOpaque(ptr).takeUnretainedValue() as Data
        var dead: UInt32 = 0
        var len = 0
        var chars = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes { raw -> OSStatus in
            guard let layout = raw.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return -1 }
            return UCKeyTranslate(layout, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0,
                                  UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysBit),
                                  &dead, chars.count, &len, &chars)
        }
        if status != noErr || len == 0 { return "Key\(keyCode)" }
        return String(utf16CodeUnits: chars, count: len)
    }
}
