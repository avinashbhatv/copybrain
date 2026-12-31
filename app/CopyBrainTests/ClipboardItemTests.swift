import XCTest
@testable import CopyBrain

// MARK: - ClipboardItem Model Tests

final class ClipboardItemTests: XCTestCase {

    func testDefaultValues() {
        let item = ClipboardItem(content: "Test")
        XCTAssertEqual(item.contentType, .plainText)
        XCTAssertFalse(item.isFavorite)
        XCTAssertFalse(item.isPinned)
        XCTAssertNil(item.snippetName)
        XCTAssertNil(item.sourceAppBundleId)
        XCTAssertNil(item.quickShortcut)
    }

    func testShortcutLabel() {
        var item = ClipboardItem(content: "Test")
        XCTAssertNil(item.shortcutLabel)

        item.quickShortcut = 3
        XCTAssertEqual(item.shortcutLabel, "⌘3")
    }

    func testPreviewTruncation() {
        let longContent = String(repeating: "A", count: 200)
        let item = ClipboardItem(content: longContent)
        XCTAssertTrue(item.preview.count <= 121) // 120 + "…"
        XCTAssertTrue(item.preview.hasSuffix("…"))
    }

    func testPreviewShortContent() {
        let item = ClipboardItem(content: "Short text")
        XCTAssertEqual(item.preview, "Short text")
    }

    func testIsURL() {
        let urlItem = ClipboardItem(content: "https://github.com", contentType: .url)
        XCTAssertTrue(urlItem.isURL)

        let textItem = ClipboardItem(content: "Just text", contentType: .plainText)
        XCTAssertFalse(textItem.isURL)
    }

    func testEquality() {
        let id = UUID()
        let now = Date()
        let item1 = ClipboardItem(id: id, content: "Test", timestamp: now)
        let item2 = ClipboardItem(id: id, content: "Test", timestamp: now)
        XCTAssertEqual(item1, item2)
    }

    func testRelativeTime() {
        let item = ClipboardItem(content: "Test", timestamp: Date())
        // Just verify it returns a non-empty string
        XCTAssertFalse(item.relativeTime.isEmpty)
    }
}
