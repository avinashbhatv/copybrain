import XCTest
@testable import CopyBrain

// MARK: - SQLiteClipboardStore Tests

final class SQLiteClipboardStoreTests: XCTestCase {

    var store: SQLiteClipboardStore!

    override func setUpWithError() throws {
        store = try SQLiteClipboardStore(inMemory: true)
    }

    override func tearDownWithError() throws {
        try store.clearAll()
        store = nil
    }

    // MARK: - Basic CRUD

    func testInsertAndFetchAll() throws {
        let item = ClipboardItem(content: "Hello, World!")
        try store.upsert(item)

        let items = try store.fetchAll()
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.content, "Hello, World!")
    }

    func testDeleteItem() throws {
        let item = ClipboardItem(content: "Delete me")
        try store.upsert(item)

        try store.delete(id: item.id)
        let items = try store.fetchAll()
        XCTAssertTrue(items.isEmpty)
    }

    func testClearHistory() throws {
        let regular = ClipboardItem(content: "Regular item")
        let favorite = ClipboardItem(content: "Favorite item", isFavorite: true)
        let pinned = ClipboardItem(content: "Pinned item", isPinned: true)

        try store.upsert(regular)
        try store.upsert(favorite)
        try store.upsert(pinned)

        try store.clearHistory()

        let items = try store.fetchAll()
        XCTAssertEqual(items.count, 2, "Favorites and pinned items should survive clearHistory")
        XCTAssertTrue(items.allSatisfy { $0.isFavorite || $0.isPinned })
    }

    // MARK: - Deduplication

    func testFindByContent() throws {
        let item = ClipboardItem(content: "Duplicate test")
        try store.upsert(item)

        let found = try store.findByContent("Duplicate test")
        XCTAssertNotNil(found)
        XCTAssertEqual(found?.id, item.id)
    }

    func testFindByContentReturnsNilForMissing() throws {
        let found = try store.findByContent("Does not exist")
        XCTAssertNil(found)
    }

    func testDeduplicationMoveToTop() throws {
        // Insert two items
        let item1 = ClipboardItem(content: "First", timestamp: Date().addingTimeInterval(-100))
        let item2 = ClipboardItem(content: "Second", timestamp: Date().addingTimeInterval(-50))
        try store.upsert(item1)
        try store.upsert(item2)

        // "Copy" first item again — simulate dedup by updating timestamp
        if var existing = try store.findByContent("First") {
            existing.timestamp = Date()
            try store.upsert(existing)
        }

        let items = try store.fetchAll()
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items.first?.content, "First", "Deduped item should be at the top (most recent)")
    }

    // MARK: - Favorites

    func testFetchFavorites() throws {
        let regular = ClipboardItem(content: "Regular")
        let favorite = ClipboardItem(content: "Favorite", isFavorite: true)

        try store.upsert(regular)
        try store.upsert(favorite)

        let favorites = try store.fetchFavorites()
        XCTAssertEqual(favorites.count, 1)
        XCTAssertEqual(favorites.first?.content, "Favorite")
    }

    func testToggleFavorite() throws {
        var item = ClipboardItem(content: "Toggle me")
        try store.upsert(item)

        // Toggle to favorite
        item.isFavorite = true
        try store.upsert(item)

        let favorites = try store.fetchFavorites()
        XCTAssertEqual(favorites.count, 1)

        // Toggle back
        item.isFavorite = false
        try store.upsert(item)

        let favoritesAfter = try store.fetchFavorites()
        XCTAssertEqual(favoritesAfter.count, 0)
    }

    func testFavoritesPersistAcrossClearHistory() throws {
        let regular = ClipboardItem(content: "Regular")
        let favorite = ClipboardItem(content: "My favorite", isFavorite: true)

        try store.upsert(regular)
        try store.upsert(favorite)

        try store.clearHistory()

        let all = try store.fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all.first?.content, "My favorite")
        XCTAssertTrue(all.first?.isFavorite == true)
    }

    // MARK: - History Truncation

    func testTruncateHistoryPreservesFavorites() throws {
        // Insert 10 regular items
        for i in 0..<10 {
            let item = ClipboardItem(
                content: "Item \(i)",
                timestamp: Date().addingTimeInterval(Double(i))
            )
            try store.upsert(item)
        }

        // Insert 3 favorites
        for i in 0..<3 {
            let fav = ClipboardItem(
                content: "Fav \(i)",
                isFavorite: true
            )
            try store.upsert(fav)
        }

        // Truncate to 5
        try store.truncateHistory(maxSize: 5)

        let all = try store.fetchAll()
        let favorites = all.filter { $0.isFavorite }
        let regular = all.filter { !$0.isFavorite }

        XCTAssertEqual(favorites.count, 3, "All favorites should be preserved")
        XCTAssertEqual(regular.count, 5, "Regular items should be truncated to max size")
    }

    func testTruncateDoesNothingWhenUnderLimit() throws {
        for i in 0..<3 {
            let item = ClipboardItem(content: "Item \(i)")
            try store.upsert(item)
        }

        try store.truncateHistory(maxSize: 10)

        let count = try store.count()
        XCTAssertEqual(count, 3)
    }

    // MARK: - Search

    func testSearchFindsMatchingItems() throws {
        try store.upsert(ClipboardItem(content: "Hello World"))
        try store.upsert(ClipboardItem(content: "Goodbye World"))
        try store.upsert(ClipboardItem(content: "Hello Swift"))

        let results = try store.search(query: "Hello")
        XCTAssertEqual(results.count, 2)
    }

    func testSearchReturnsEmptyForNoMatch() throws {
        try store.upsert(ClipboardItem(content: "Hello World"))

        let results = try store.search(query: "zzzzz")
        XCTAssertTrue(results.isEmpty)
    }

    // MARK: - Snippets

    func testFetchSnippets() throws {
        let snippet = ClipboardItem(
            content: "kubectl config use-context prod",
            isFavorite: true,
            snippetName: "kubectl ctx"
        )
        let regular = ClipboardItem(content: "Regular item")

        try store.upsert(snippet)
        try store.upsert(regular)

        let snippets = try store.fetchSnippets()
        XCTAssertEqual(snippets.count, 1)
        XCTAssertEqual(snippets.first?.snippetName, "kubectl ctx")
    }

    // MARK: - Pinned Items

    func testPinnedItemsSurviveClearHistory() throws {
        let regular = ClipboardItem(content: "Regular")
        let pinned = ClipboardItem(content: "Pinned", isPinned: true)

        try store.upsert(regular)
        try store.upsert(pinned)

        try store.clearHistory()

        let all = try store.fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertTrue(all.first?.isPinned == true)
    }

    // MARK: - Content Type

    func testURLContentType() throws {
        let item = ClipboardItem(
            content: "https://github.com",
            contentType: .url
        )
        try store.upsert(item)

        let items = try store.fetchAll()
        XCTAssertEqual(items.first?.contentType, .url)
    }

    // MARK: - Quick Shortcuts

    func testAssignShortcut() throws {
        var item = ClipboardItem(content: "My password", isFavorite: true)
        item.quickShortcut = 1
        try store.upsert(item)

        let found = try store.findByShortcut(1)
        XCTAssertNotNil(found)
        XCTAssertEqual(found?.content, "My password")
        XCTAssertEqual(found?.quickShortcut, 1)
    }

    func testFetchWithShortcuts() throws {
        var item1 = ClipboardItem(content: "Shortcut 1")
        item1.quickShortcut = 1
        var item2 = ClipboardItem(content: "Shortcut 3")
        item2.quickShortcut = 3
        let item3 = ClipboardItem(content: "No shortcut")

        try store.upsert(item1)
        try store.upsert(item2)
        try store.upsert(item3)

        let shortcuts = try store.fetchWithShortcuts()
        XCTAssertEqual(shortcuts.count, 2)
        XCTAssertEqual(shortcuts[0].quickShortcut, 1)
        XCTAssertEqual(shortcuts[1].quickShortcut, 3)
    }

    func testClearShortcut() throws {
        var item = ClipboardItem(content: "Has shortcut")
        item.quickShortcut = 5
        try store.upsert(item)

        try store.clearShortcut(5)

        let found = try store.findByShortcut(5)
        XCTAssertNil(found)

        // Item should still exist, just without shortcut
        let all = try store.fetchAll()
        XCTAssertEqual(all.count, 1)
        XCTAssertNil(all.first?.quickShortcut)
    }

    func testReassignShortcutClearsOld() throws {
        var item1 = ClipboardItem(content: "First item")
        item1.quickShortcut = 1
        try store.upsert(item1)

        // Clear shortcut 1 from old item, assign to new
        try store.clearShortcut(1)
        var item2 = ClipboardItem(content: "Second item")
        item2.quickShortcut = 1
        try store.upsert(item2)

        let found = try store.findByShortcut(1)
        XCTAssertEqual(found?.content, "Second item")

        let shortcuts = try store.fetchWithShortcuts()
        XCTAssertEqual(shortcuts.count, 1)
    }

    func testFindByShortcutReturnsNilForUnassigned() throws {
        let found = try store.findByShortcut(7)
        XCTAssertNil(found)
    }

    // MARK: - Metadata

    func testSourceAppMetadata() throws {
        let item = ClipboardItem(
            content: "From Safari",
            sourceAppBundleId: "com.apple.Safari",
            sourceAppName: "Safari"
        )
        try store.upsert(item)

        let items = try store.fetchAll()
        XCTAssertEqual(items.first?.sourceAppBundleId, "com.apple.Safari")
        XCTAssertEqual(items.first?.sourceAppName, "Safari")
    }
}
