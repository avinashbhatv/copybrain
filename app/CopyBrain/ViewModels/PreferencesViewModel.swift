import SwiftUI
import Combine

// MARK: - PreferencesViewModel

/// ViewModel for the Preferences window.
@MainActor
final class PreferencesViewModel: ObservableObject {

    @Published var maxHistorySize: Double
    @Published var keepHistory: Bool
    @Published var deduplicateEnabled: Bool
    @Published var copyFilesEnabled: Bool
    @Published var sensitiveClearSeconds: Int
    @Published var requireAuthForSensitive: Bool
    @Published var launchAtLogin: Bool
    @Published var ignoredApps: [String]
    @Published var exclusionPatterns: [String]
    @Published var appearance: AppAppearance
    @Published var mappingsText: String
    @Published var hotkey: HotkeyCombo
    @Published var hotkeyMessage: String = ""
    @Published var newIgnoredApp: String = ""
    @Published var newExclusionPattern: String = ""
    @Published var hasAccessibilityPermission: Bool = false

    private let preferences: AppPreferences
    private var cancellables = Set<AnyCancellable>()

    init(preferences: AppPreferences = .shared) {
        self.preferences = preferences
        self.maxHistorySize = Double(preferences.maxHistorySize)
        self.keepHistory = preferences.keepHistoryBetweenRestarts
        self.deduplicateEnabled = preferences.deduplicateEnabled
        self.copyFilesEnabled = preferences.copyFilesEnabled
        self.sensitiveClearSeconds = preferences.sensitiveClearSeconds
        self.requireAuthForSensitive = preferences.requireAuthForSensitive
        self.launchAtLogin = preferences.launchAtLogin
        self.ignoredApps = preferences.ignoredAppBundleIds
        self.exclusionPatterns = preferences.exclusionPatterns
        self.appearance = preferences.appearance
        self.mappingsText = preferences.mappingsText
        self.hotkey = preferences.hotkey
        self.hasAccessibilityPermission = PasteService.hasAccessibilityPermission

        setupBindings()
    }

    private func setupBindings() {
        $mappingsText
            .dropFirst()
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] value in
                self?.preferences.mappingsText = value
            }
            .store(in: &cancellables)

        $hotkey
            .dropFirst()
            .sink { [weak self] value in
                self?.preferences.hotkey = value
                self?.hotkeyMessage = ""
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .hotkeyRejected)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.hotkey = self.preferences.hotkey
                self.hotkeyMessage = "That shortcut is already used by macOS or another app. Previous shortcut restored."
            }
            .store(in: &cancellables)

        $appearance
            .dropFirst()
            .sink { [weak self] value in
                self?.preferences.appearance = value
            }
            .store(in: &cancellables)

        $maxHistorySize
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] value in
                self?.preferences.maxHistorySize = Int(value)
            }
            .store(in: &cancellables)

        $keepHistory
            .dropFirst()
            .sink { [weak self] value in
                self?.preferences.keepHistoryBetweenRestarts = value
            }
            .store(in: &cancellables)

        $deduplicateEnabled
            .dropFirst()
            .sink { [weak self] value in
                self?.preferences.deduplicateEnabled = value
            }
            .store(in: &cancellables)

        $sensitiveClearSeconds
            .dropFirst()
            .sink { [weak self] value in self?.preferences.sensitiveClearSeconds = value }
            .store(in: &cancellables)

        $requireAuthForSensitive
            .dropFirst()
            .sink { [weak self] value in self?.preferences.requireAuthForSensitive = value }
            .store(in: &cancellables)

        $copyFilesEnabled
            .dropFirst()
            .sink { [weak self] value in
                self?.preferences.copyFilesEnabled = value
            }
            .store(in: &cancellables)

        $launchAtLogin
            .dropFirst()
            .sink { [weak self] value in
                self?.preferences.launchAtLogin = value
            }
            .store(in: &cancellables)
    }

    /// Parsed view of the editor text for live validation.
    var parsedMappings: TextMappings { TextMappings(text: mappingsText) }

    // MARK: - Actions

    func addIgnoredApp() {
        let trimmed = newIgnoredApp.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !ignoredApps.contains(trimmed) else { return }
        ignoredApps.append(trimmed)
        preferences.ignoredAppBundleIds = ignoredApps
        newIgnoredApp = ""
    }

    func removeIgnoredApp(at offsets: IndexSet) {
        ignoredApps.remove(atOffsets: offsets)
        preferences.ignoredAppBundleIds = ignoredApps
    }

    func addExclusionPattern() {
        let trimmed = newExclusionPattern.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !exclusionPatterns.contains(trimmed) else { return }
        // Validate regex
        if (try? NSRegularExpression(pattern: trimmed)) != nil {
            exclusionPatterns.append(trimmed)
            preferences.exclusionPatterns = exclusionPatterns
            newExclusionPattern = ""
        }
    }

    func removeExclusionPattern(at offsets: IndexSet) {
        exclusionPatterns.remove(atOffsets: offsets)
        preferences.exclusionPatterns = exclusionPatterns
    }

    /// Get list of running apps for "Pick running app" helper
    func getRunningApps() -> [(name: String, bundleId: String)] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app in
                guard let name = app.localizedName, let bid = app.bundleIdentifier else { return nil }
                return (name: name, bundleId: bid)
            }
            .sorted { $0.name < $1.name }
    }

    func addRunningApp(_ bundleId: String) {
        guard !ignoredApps.contains(bundleId) else { return }
        ignoredApps.append(bundleId)
        preferences.ignoredAppBundleIds = ignoredApps
    }

    func requestAccessibility() {
        PasteService.resetStaleAccessibilityEntry()
        PasteService.requestAccessibilityPermission()
    }

    private var accessibilityTimer: Timer?

    /// Poll while the Preferences window is open so the status updates right after granting.
    func startAccessibilityPolling() {
        accessibilityTimer?.invalidate()
        accessibilityTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshAccessibilityStatus() }
        }
    }

    func stopAccessibilityPolling() {
        accessibilityTimer?.invalidate()
        accessibilityTimer = nil
    }

    func refreshAccessibilityStatus() {
        hasAccessibilityPermission = PasteService.hasAccessibilityPermission
    }
}
