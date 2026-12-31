import Foundation
import SQLite

// MARK: - SQLite Implementation of ClipboardStore

final class SQLiteClipboardStore: ClipboardStore {

    private let db: Connection

    // Table definition
    private let items = Table("clipboard_items")
    private let colId = SQLite.Expression<String>("id")
    private let colContent = SQLite.Expression<String>("content")
    private let colContentType = SQLite.Expression<String>("content_type")
    private let colTimestamp = SQLite.Expression<Double>("timestamp")
    private let colSourceAppBundleId = SQLite.Expression<String?>("source_app_bundle_id")
    private let colSourceAppName = SQLite.Expression<String?>("source_app_name")
    private let colIsFavorite = SQLite.Expression<Bool>("is_favorite")
    private let colIsPinned = SQLite.Expression<Bool>("is_pinned")
    private let colSnippetName = SQLite.Expression<String?>("snippet_name")
    private let colQuickShortcut = SQLite.Expression<Int?>("quick_shortcut")
    private let colImageData = SQLite.Expression<Data?>("image_data")
    private let colImageHash = SQLite.Expression<String?>("image_hash")
    private let colOcrText = SQLite.Expression<String?>("ocr_text")
    private let colIsSensitive = SQLite.Expression<Bool>("is_sensitive")

    init(dbPath: String? = nil) throws {
        let path = dbPath ?? SQLiteClipboardStore.defaultDBPath()
        // Ensure directory exists
        let dir = (path as NSString).deletingLastPathComponent
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        db = try Connection(path)
        try createTable()
    }

    /// In-memory store for testing
    init(inMemory: Bool) throws {
        db = try Connection(.inMemory)
        try createTable()
    }

    private static func defaultDBPath() -> String {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let appDir = appSupport.appendingPathComponent("CopyBrain", isDirectory: true)
        return appDir.appendingPathComponent("copybrain.sqlite3").path
    }

    private func createTable() throws {
        try db.run(items.create(ifNotExists: true) { t in
            t.column(colId, primaryKey: true)
            t.column(colContent)
            t.column(colContentType, defaultValue: SQLite.Expression<String>(value: "plain_text"))
            t.column(colTimestamp)
            t.column(colSourceAppBundleId)
            t.column(colSourceAppName)
            t.column(colIsFavorite, defaultValue: SQLite.Expression<Bool>(value: false))
            t.column(colIsPinned, defaultValue: SQLite.Expression<Bool>(value: false))
            t.column(colSnippetName)
            t.column(colQuickShortcut)
        })

        // Create index on content for dedup lookups
        try? db.run(items.createIndex(colContent, ifNotExists: true))
        try? db.run(items.createIndex(colTimestamp, ifNotExists: true))

        // Migration: add columns if table already existed without them
        _ = try? db.run(items.addColumn(colQuickShortcut))
        _ = try? db.run(items.addColumn(colImageData))
        _ = try? db.run(items.addColumn(colImageHash))
        _ = try? db.run(items.addColumn(colOcrText))
        _ = try? db.run(items.addColumn(colIsSensitive, defaultValue: false))

        // Index on image_hash for dedup lookups
        try? db.run(items.createIndex(colImageHash, ifNotExists: true))
    }

    // MARK: - Mapping

    private func rowToItem(_ row: Row) -> ClipboardItem {
        ClipboardItem(
            id: UUID(uuidString: row[colId]) ?? UUID(),
            content: row[colContent],
            contentType: ClipboardItem.ContentType(rawValue: row[colContentType]) ?? .plainText,
            timestamp: Date(timeIntervalSince1970: row[colTimestamp]),
            sourceAppBundleId: row[colSourceAppBundleId],
            sourceAppName: row[colSourceAppName],
            isFavorite: row[colIsFavorite],
            isPinned: row[colIsPinned],
            snippetName: row[colSnippetName],
            quickShortcut: row[colQuickShortcut],
            imageData: row[colImageData],
            imageHash: row[colImageHash],
            ocrText: row[colOcrText],
            isSensitive: row[colIsSensitive]
        )
    }

    // MARK: - ClipboardStore Protocol

    func fetchAll() throws -> [ClipboardItem] {
        let query = items.order(colIsPinned.desc, colTimestamp.desc)
        return try db.prepare(query).map(rowToItem)
    }

    func fetchFavorites() throws -> [ClipboardItem] {
        let query = items.filter(colIsFavorite == true).order(colTimestamp.desc)
        return try db.prepare(query).map(rowToItem)
    }

    func fetchPinned() throws -> [ClipboardItem] {
        let query = items.filter(colIsPinned == true).order(colTimestamp.desc)
        return try db.prepare(query).map(rowToItem)
    }

    func fetchSnippets() throws -> [ClipboardItem] {
        let query = items.filter(colSnippetName != nil && colIsFavorite == true).order(colSnippetName)
        return try db.prepare(query).map(rowToItem)
    }

    func upsert(_ item: ClipboardItem) throws {
        let insert = items.insert(or: .replace,
            colId <- item.id.uuidString,
            colContent <- item.content,
            colContentType <- item.contentType.rawValue,
            colTimestamp <- item.timestamp.timeIntervalSince1970,
            colSourceAppBundleId <- item.sourceAppBundleId,
            colSourceAppName <- item.sourceAppName,
            colIsFavorite <- item.isFavorite,
            colIsPinned <- item.isPinned,
            colSnippetName <- item.snippetName,
            colQuickShortcut <- item.quickShortcut,
            colImageData <- item.imageData,
            colImageHash <- item.imageHash,
            colOcrText <- item.ocrText,
            colIsSensitive <- item.isSensitive
        )
        try db.run(insert)
    }

    func delete(id: UUID) throws {
        let row = items.filter(colId == id.uuidString)
        try db.run(row.delete())
    }

    func clearHistory() throws {
        let nonProtected = items.filter(colIsFavorite == false && colIsPinned == false)
        try db.run(nonProtected.delete())
    }

    func clearAll() throws {
        try db.run(items.delete())
    }

    func findByContent(_ content: String) throws -> ClipboardItem? {
        // Exact match first; then ignore leading/trailing whitespace so "text" and "text\n"
        // (some apps put both on the clipboard) count as the same entry.
        if let exact = try db.pluck(items.filter(colContent == content).limit(1)) { return rowToItem(exact) }
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let fuzzy = items.filter(Expression<Bool>("trim(content, char(32,9,10,13)) = ?", [trimmed])).limit(1)
        return try db.pluck(fuzzy).map(rowToItem)
    }

    func findByImageHash(_ hash: String) throws -> ClipboardItem? {
        let query = items.filter(colImageHash == hash).limit(1)
        return try db.pluck(query).map(rowToItem)
    }

    func truncateHistory(maxSize: Int) throws {
        // Get count of non-favorite, non-pinned items
        let regularItems = items.filter(colIsFavorite == false && colIsPinned == false)
        let totalRegular = try db.scalar(regularItems.count)

        if totalRegular > maxSize {
            let excess = totalRegular - maxSize
            // Get IDs of oldest excess items
            let oldestQuery = regularItems
                .order(colTimestamp.asc)
                .limit(excess)
                .select(colId)

            let idsToDelete = try db.prepare(oldestQuery).map { $0[colId] }
            for idStr in idsToDelete {
                let target = items.filter(colId == idStr)
                try db.run(target.delete())
            }
        }
    }

    func search(query: String) throws -> [ClipboardItem] {
        let pattern = "%\(query)%"
        let searchQuery = items
            // Sensitive items never match on their text (only the name/mask is visible)
            .filter((colContent.like(pattern) && colIsSensitive == false) || colOcrText.like(pattern))
            .order(colIsPinned.desc, colTimestamp.desc)
        return try db.prepare(searchQuery).map(rowToItem)
    }

    func setOCRText(id: UUID, text: String) throws {
        let row = items.filter(colId == id.uuidString)
        try db.run(row.update(colOcrText <- text))
    }

    func fetchImagesNeedingOCR(limit: Int) throws -> [ClipboardItem] {
        let query = items
            .filter(colContentType == ClipboardItem.ContentType.image.rawValue && colOcrText == nil)
            .order(colTimestamp.desc)
            .limit(limit)
        return try db.prepare(query).map(rowToItem)
    }

    func count() throws -> Int {
        return try db.scalar(items.count)
    }

    func fetchWithShortcuts() throws -> [ClipboardItem] {
        let query = items.filter(colQuickShortcut != nil).order(colQuickShortcut.asc)
        return try db.prepare(query).map(rowToItem)
    }

    func findByShortcut(_ number: Int) throws -> ClipboardItem? {
        let query = items.filter(colQuickShortcut == number).limit(1)
        return try db.pluck(query).map(rowToItem)
    }

    func clearShortcut(_ number: Int) throws {
        let matching = items.filter(colQuickShortcut == number)
        try db.run(matching.update(colQuickShortcut <- nil as Int?))
    }
}
