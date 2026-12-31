import XCTest
@testable import CopyBrain

// MARK: - AppPreferences Tests

final class AppPreferencesTests: XCTestCase {

    func testExclusionPatternMatching() {
        let prefs = AppPreferences.shared

        // Save original and set test patterns
        let originalPatterns = prefs.exclusionPatterns
        prefs.exclusionPatterns = [
            "^\\d{6}$",           // 6-digit OTP
            "password:\\s*\\S+",  // password: something
        ]

        // Test OTP match
        XCTAssertTrue(prefs.matchesExclusionPattern("123456"))
        XCTAssertFalse(prefs.matchesExclusionPattern("12345"))  // Only 5 digits
        XCTAssertFalse(prefs.matchesExclusionPattern("Hello World"))

        // Test password match
        XCTAssertTrue(prefs.matchesExclusionPattern("password: secret123"))
        XCTAssertFalse(prefs.matchesExclusionPattern("my regular text"))

        // Restore
        prefs.exclusionPatterns = originalPatterns
    }

    func testIgnoredAppCheck() {
        let prefs = AppPreferences.shared

        let original = prefs.ignoredAppBundleIds
        prefs.ignoredAppBundleIds = ["com.1password.app", "com.apple.keychainaccess"]

        XCTAssertTrue(prefs.isAppIgnored("com.1password.app"))
        XCTAssertTrue(prefs.isAppIgnored("com.apple.keychainaccess"))
        XCTAssertFalse(prefs.isAppIgnored("com.apple.Safari"))

        prefs.ignoredAppBundleIds = original
    }
}
