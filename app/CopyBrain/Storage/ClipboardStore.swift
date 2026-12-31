import Foundation

// MARK: - ClipboardStore Protocol

/// Abstract storage layer for CopyBrain clipboard items.
/// Implementations can be SQLite, CoreData, or future iCloud sync.
protocol ClipboardStore {
    /// Fetch all items, ordered by timestamp descending.
    func fetchAll() throws -> [ClipboardItem]

    /// Fetch only favorited items.
    func fetchFavorites() throws -> [ClipboardItem]

    /// Fetch only pinned items.
    func fetchPinned() throws -> [ClipboardItem]

    /// Fetch snippets (favorites with a snippet name).
    func fetchSnippets() throws -> [ClipboardItem]

    /// Insert or update an item.
    func upsert(_ item: ClipboardItem) throws

    /// Delete an item by ID.
    func delete(id: UUID) throws

    /// Delete all non-favorite, non-pinned items.
    func clearHistory() throws

    /// Delete all items including favorites.
    func clearAll() throws

    /// Find duplicate by content (text).
    func findByContent(_ content: String) throws -> ClipboardItem?

    /// Find duplicate by image hash.
    func findByImageHash(_ hash: String) throws -> ClipboardItem?

    /// Truncate history to max size, preserving favorites and pinned items.
    func truncateHistory(maxSize: Int) throws

    /// Search items by query string (fuzzy).
    func search(query: String) throws -> [ClipboardItem]

    /// Count of all items (excluding favorites-only).
    func count() throws -> Int

    /// Fetch items that have a quick shortcut assigned.
    func fetchWithShortcuts() throws -> [ClipboardItem]

    /// Find item by its assigned quick shortcut number (1-9).
    func findByShortcut(_ number: Int) throws -> ClipboardItem?

    /// Save OCR text for an image item without touching its other fields.
    func setOCRText(id: UUID, text: String) throws

    /// Image items that have not been through OCR yet (newest first).
    func fetchImagesNeedingOCR(limit: Int) throws -> [ClipboardItem]

    /// Clear a shortcut number from any item that currently has it (to avoid duplicates).
    func clearShortcut(_ number: Int) throws
}
