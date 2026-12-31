import ServiceManagement

// MARK: - Launch at Login Helper

/// Manages the "Launch at Login" functionality using SMAppService (macOS 13+).
enum LaunchAtLoginHelper {

    static func setLaunchAtLogin(_ enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                print("⚠️ CopyBrain: Failed to \(enabled ? "enable" : "disable") launch at login: \(error)")
            }
        }
    }

    static var isEnabled: Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return false
    }
}
