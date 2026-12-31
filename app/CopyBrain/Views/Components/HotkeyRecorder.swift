import SwiftUI
import AppKit

// MARK: - HotkeyRecorder

/// Click the field, then press the new shortcut. Esc cancels. Needs at least one of ⌘ ⌃ ⌥.
struct HotkeyRecorder: NSViewRepresentable {
    @Binding var combo: HotkeyCombo
    var onInvalid: () -> Void = {}

    func makeNSView(context: Context) -> RecorderField {
        let f = RecorderField()
        f.onCapture = { c in
            if c.isValid { combo = c } else { onInvalid() }
        }
        f.refresh(combo)
        return f
    }

    func updateNSView(_ f: RecorderField, context: Context) {
        f.onCapture = { c in
            if c.isValid { combo = c } else { onInvalid() }
        }
        f.refresh(combo)
    }

    final class RecorderField: NSButton {
        var onCapture: ((HotkeyCombo) -> Void)?
        private var recording = false { didSet { updateTitle() } }
        private var current = HotkeyCombo.default

        override init(frame: NSRect) {
            super.init(frame: frame)
            bezelStyle = .rounded
            setButtonType(.momentaryPushIn)
            target = self
            action = #selector(toggle)
            font = .monospacedSystemFont(ofSize: 13, weight: .medium)
        }
        required init?(coder: NSCoder) { fatalError() }

        override var acceptsFirstResponder: Bool { true }
        override var intrinsicContentSize: NSSize { NSSize(width: 150, height: 24) }

        func refresh(_ c: HotkeyCombo) { current = c; updateTitle() }

        private func updateTitle() { title = recording ? "Press shortcut…" : current.displayString }

        @objc private func toggle() {
            recording.toggle()
            if recording { window?.makeFirstResponder(self) }
        }

        override func resignFirstResponder() -> Bool { recording = false; return super.resignFirstResponder() }

        // performKeyEquivalent catches ⌘-combos before the menu does.
        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard recording else { return false }
            handle(event)
            return true
        }

        override func keyDown(with event: NSEvent) {
            guard recording else { super.keyDown(with: event); return }
            handle(event)
        }

        private func handle(_ event: NSEvent) {
            if event.keyCode == 53 { recording = false; return } // Esc
            let combo = HotkeyCombo(keyCode: UInt32(event.keyCode),
                                    modifiers: HotkeyCombo.carbonModifiers(from: event.modifierFlags))
            recording = false
            onCapture?(combo)
        }
    }
}
