import Foundation
import Combine
import AppKit

// MARK: - Appearance

enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

// MARK: - AppPreferences

/// Centralized preferences for CopyBrain, backed by UserDefaults.
final class AppPreferences: ObservableObject {
    static let shared = AppPreferences()

    private let defaults = UserDefaults.standard

    // Keys
    private enum Keys {
        static let maxHistorySize = "maxHistorySize"
        static let keepHistoryBetweenRestarts = "keepHistoryBetweenRestarts"
        static let deduplicateEnabled = "deduplicateEnabled"
        static let copyFilesEnabled = "copyFilesEnabled"
        static let sensitiveClearSeconds = "sensitiveClearSeconds"
        static let requireAuthForSensitive = "requireAuthForSensitive"
        static let ignoredAppBundleIds = "ignoredAppBundleIds"
        static let launchAtLogin = "launchAtLogin"
        static let exclusionPatterns = "exclusionPatterns"
        static let appearance = "appearance"
        static let mappingsText = "mappingsText"
        static let hotkeyKeyCode = "hotkeyKeyCode"
        static let hotkeyModifiers = "hotkeyModifiers"
    }

    @Published var maxHistorySize: Int {
        didSet { defaults.set(maxHistorySize, forKey: Keys.maxHistorySize) }
    }

    @Published var keepHistoryBetweenRestarts: Bool {
        didSet { defaults.set(keepHistoryBetweenRestarts, forKey: Keys.keepHistoryBetweenRestarts) }
    }

    @Published var deduplicateEnabled: Bool {
        didSet { defaults.set(deduplicateEnabled, forKey: Keys.deduplicateEnabled) }
    }

    /// When false (default), copying files in Finder is ignored, so file contents are never stored.
    /// Screenshots and images copied from apps are unaffected.
    @Published var copyFilesEnabled: Bool {
        didSet { defaults.set(copyFilesEnabled, forKey: Keys.copyFilesEnabled) }
    }

    /// Seconds after pasting a sensitive item before the clipboard is cleared (0 = never).
    @Published var sensitiveClearSeconds: Int {
        didSet { defaults.set(sensitiveClearSeconds, forKey: Keys.sensitiveClearSeconds) }
    }

    /// Ask for Touch ID / password before pasting a sensitive item.
    @Published var requireAuthForSensitive: Bool {
        didSet { defaults.set(requireAuthForSensitive, forKey: Keys.requireAuthForSensitive) }
    }

    @Published var ignoredAppBundleIds: [String] {
        didSet { defaults.set(ignoredAppBundleIds, forKey: Keys.ignoredAppBundleIds) }
    }

    @Published var launchAtLogin: Bool {
        didSet {
            defaults.set(launchAtLogin, forKey: Keys.launchAtLogin)
            LaunchAtLoginHelper.setLaunchAtLogin(launchAtLogin)
        }
    }

    /// Raw `key=value` text edited in Preferences → Mappings.
    @Published var mappingsText: String {
        didSet { defaults.set(mappingsText, forKey: Keys.mappingsText) }
    }

    var mappings: TextMappings { TextMappings(text: mappingsText) }

    @Published var appearance: AppAppearance {
        didSet {
            defaults.set(appearance.rawValue, forKey: Keys.appearance)
            applyAppearance()
        }
    }

    /// Apply the chosen theme app-wide (popup + preferences). `nil` follows the system.
    func applyAppearance() {
        NSApp?.appearance = appearance.nsAppearance
        for window in NSApp?.windows ?? [] { window.appearance = appearance.nsAppearance }
    }

    /// Global shortcut that opens the popup (default ⇧⌘V). Changing it re-registers the hotkey immediately.
    @Published var hotkey: HotkeyCombo {
        didSet {
            defaults.set(Int(hotkey.keyCode), forKey: Keys.hotkeyKeyCode)
            defaults.set(Int(hotkey.modifiers), forKey: Keys.hotkeyModifiers)
            NotificationCenter.default.post(name: .hotkeyChanged, object: nil)
        }
    }

    @Published var exclusionPatterns: [String] {
        didSet { defaults.set(exclusionPatterns, forKey: Keys.exclusionPatterns) }
    }

    private init() {
        // Register defaults
        defaults.register(defaults: [
            Keys.maxHistorySize: 200,
            Keys.keepHistoryBetweenRestarts: true,
            Keys.deduplicateEnabled: true,
            Keys.copyFilesEnabled: false,
            Keys.sensitiveClearSeconds: 30,
            Keys.requireAuthForSensitive: false,
            Keys.ignoredAppBundleIds: [String](),
            Keys.launchAtLogin: false,
            Keys.exclusionPatterns: [String](),
            Keys.appearance: AppAppearance.system.rawValue,
        ])

        self.maxHistorySize = defaults.integer(forKey: Keys.maxHistorySize)
        self.keepHistoryBetweenRestarts = defaults.bool(forKey: Keys.keepHistoryBetweenRestarts)
        self.deduplicateEnabled = defaults.bool(forKey: Keys.deduplicateEnabled)
        self.copyFilesEnabled = defaults.bool(forKey: Keys.copyFilesEnabled)
        self.sensitiveClearSeconds = defaults.integer(forKey: Keys.sensitiveClearSeconds)
        self.requireAuthForSensitive = defaults.bool(forKey: Keys.requireAuthForSensitive)
        self.ignoredAppBundleIds = defaults.stringArray(forKey: Keys.ignoredAppBundleIds) ?? []
        self.launchAtLogin = defaults.bool(forKey: Keys.launchAtLogin)
        self.exclusionPatterns = defaults.stringArray(forKey: Keys.exclusionPatterns) ?? []
        self.mappingsText = defaults.string(forKey: Keys.mappingsText) ?? ""
        if defaults.object(forKey: Keys.hotkeyKeyCode) != nil {
            let c = HotkeyCombo(keyCode: UInt32(defaults.integer(forKey: Keys.hotkeyKeyCode)),
                                modifiers: UInt32(defaults.integer(forKey: Keys.hotkeyModifiers)))
            self.hotkey = c.isValid ? c : .default
        } else {
            self.hotkey = .default
        }
        self.appearance = AppAppearance(rawValue: defaults.string(forKey: Keys.appearance) ?? "") ?? .system
    }

    /// Check if a bundle id is in the ignored list
    func isAppIgnored(_ bundleId: String) -> Bool {
        ignoredAppBundleIds.contains(bundleId)
    }

    /// Check if content matches any exclusion regex pattern
    func matchesExclusionPattern(_ content: String) -> Bool {
        for pattern in exclusionPatterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: []) {
                let range = NSRange(content.startIndex..., in: content)
                if regex.firstMatch(in: content, options: [], range: range) != nil {
                    return true
                }
            }
        }
        return false
    }
}

extension Notification.Name {
    static let hotkeyChanged = Notification.Name("CopyBrainHotkeyChanged")
    static let hotkeyRejected = Notification.Name("CopyBrainHotkeyRejected")
}
