import SwiftUI
import Combine

// MARK: - ClipboardViewModel

/// Main ViewModel for the clipboard history popup.
/// Manages items, search, favorites, and actions.
/// Supports text, URL, and image clipboard items.
@MainActor
final class ClipboardViewModel: ObservableObject {

    // MARK: - Published Properties

    @Published var items: [ClipboardItem] = []
    @Published var filteredItems: [ClipboardItem] = []
    @Published var favorites: [ClipboardItem] = []
    @Published var snippets: [ClipboardItem] = []
    @Published var searchQuery: String = ""
    @Published var selectedIndex: Int = 0
    @Published var isShowingFavorites: Bool = false
    @Published var shortcutItems: [ClipboardItem] = []  // Items with ⌘1-9 shortcuts
    @Published var isAssigningShortcut: Bool = false     // Shortcut assignment mode
    @Published var shortcutAssignTarget: ClipboardItem?  // Item being assigned a shortcut

    // Smart paste (⌥↵): transform picker state
    struct TransformOption: Identifiable {
        let id: String
        let title: String
        let output: String
    }
    @Published var isRecognizingText: Bool = false

    // Visual diff (⌘D to mark two entries)
    @Published var diffBase: ClipboardItem?
    @Published var diff: TextDiff?
    @Published var diffLeftItem: ClipboardItem?
    @Published var diffRightItem: ClipboardItem?
    var isShowingDiff: Bool { diff != nil }
    @Published var transformSource: ClipboardItem?
    @Published var transformOptions: [TransformOption] = []
    @Published var transformIndex: Int = 0
    var isChoosingTransform: Bool { transformSource != nil }

    // MARK: - Dependencies

    private let store: ClipboardStore
    private let preferences: AppPreferences
    private let monitor: PasteboardMonitor
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Init

    init(store: ClipboardStore, preferences: AppPreferences = .shared, monitor: PasteboardMonitor = PasteboardMonitor()) {
        self.store = store
        self.preferences = preferences
        self.monitor = monitor

        setupBindings()
        setupMonitor()
        loadItems()
        backfillOCR()
    }

    // MARK: - Setup

    private func setupBindings() {
        // React to search query changes
        $searchQuery
            .debounce(for: .milliseconds(100), scheduler: RunLoop.main)
            .sink { [weak self] query in
                self?.filterItems(query: query)
            }
            .store(in: &cancellables)
    }

    private func setupMonitor() {
        // Text content callback
        monitor.onNewClipboardContent = { [weak self] content, contentType, bundleId, appName in
            Task { @MainActor in
                self?.handleNewContent(content, contentType: contentType, bundleId: bundleId, appName: appName)
            }
        }

        // Image content callback
        monitor.onNewImageContent = { [weak self] imageData, imageHash, bundleId, appName in
            Task { @MainActor in
                self?.handleNewImageContent(imageData, imageHash: imageHash, bundleId: bundleId, appName: appName)
            }
        }

        monitor.startMonitoring()
    }

    // MARK: - Data Loading

    func loadItems() {
        do {
            items = try store.fetchAll()
            favorites = try store.fetchFavorites()
            snippets = try store.fetchSnippets()
            shortcutItems = try store.fetchWithShortcuts()
            filterItems(query: searchQuery)
        } catch {
            print("⚠️ CopyBrain: Failed to load items: \(error)")
        }
    }

    private func filterItems(query: String) {
        if query.isEmpty {
            filteredItems = items
        } else {
            do {
                filteredItems = try store.search(query: query)
            } catch {
                // Fallback to in-memory filter
                let lowered = query.lowercased()
                filteredItems = items.filter {
                    (!$0.isSensitive && $0.content.lowercased().contains(lowered)) ||
                    ($0.ocrText?.lowercased().contains(lowered) ?? false) ||
                    ($0.contentType == .image && "image".contains(lowered))
                }
            }
        }
        // Mappings (Preferences → Mappings): matching keys float to the top, exact match first
        let mappingItems = preferences.mappings.matches(query).map(TextMappings.item(for:))
        if !mappingItems.isEmpty {
            filteredItems = mappingItems + filteredItems
        }
        // Reset selection
        selectedIndex = 0
    }

    // MARK: - Clipboard Content Handling

    private func handleNewContent(_ content: String, contentType: ClipboardItem.ContentType, bundleId: String?, appName: String?) {
        do {
            if preferences.deduplicateEnabled, let existing = try store.findByContent(content) {
                // Move to top by updating timestamp
                var updated = existing
                updated.timestamp = Date()
                updated.sourceAppBundleId = bundleId
                updated.sourceAppName = appName
                try store.upsert(updated)
            } else {
                let item = ClipboardItem(
                    content: content,
                    contentType: contentType,
                    sourceAppBundleId: bundleId,
                    sourceAppName: appName
                )
                try store.upsert(item)
            }

            // Truncate if needed
            try store.truncateHistory(maxSize: preferences.maxHistorySize)

            // Reload
            loadItems()
        } catch {
            print("⚠️ CopyBrain: Failed to save clipboard content: \(error)")
        }
    }

    private func handleNewImageContent(_ imageData: Data, imageHash: String, bundleId: String?, appName: String?) {
        do {
            if preferences.deduplicateEnabled, let existing = try store.findByImageHash(imageHash) {
                // Move to top by updating timestamp
                var updated = existing
                updated.timestamp = Date()
                updated.sourceAppBundleId = bundleId
                updated.sourceAppName = appName
                try store.upsert(updated)
            } else {
                let item = ClipboardItem(
                    content: "[Image]",
                    contentType: .image,
                    sourceAppBundleId: bundleId,
                    sourceAppName: appName,
                    imageData: imageData,
                    imageHash: imageHash
                )
                try store.upsert(item)
                runOCR(for: item)
            }

            // Truncate if needed
            try store.truncateHistory(maxSize: preferences.maxHistorySize)

            // Reload
            loadItems()
        } catch {
            print("⚠️ CopyBrain: Failed to save image clipboard content: \(error)")
        }
    }

    // MARK: - Actions

    /// Select and paste the item at the current index
    func pasteSelected() {
        guard !filteredItems.isEmpty, selectedIndex >= 0, selectedIndex < filteredItems.count else { return }
        let item = filteredItems[selectedIndex]
        pasteItem(item)
    }

    /// Paste a specific item (handles both text and images)
    func pasteItem(_ item: ClipboardItem) {
        PasteService.shared.pasteItem(item)
    }

    /// Toggle favorite status
    func toggleFavorite(_ item: ClipboardItem) {
        guard !item.isMapping else { return }
        do {
            var updated = item
            updated.isFavorite.toggle()
            try store.upsert(updated)
            loadItems()
        } catch {
            print("⚠️ CopyBrain: Failed to toggle favorite: \(error)")
        }
    }

    /// Toggle pin status
    func togglePin(_ item: ClipboardItem) {
        guard !item.isMapping else { return }
        do {
            var updated = item
            updated.isPinned.toggle()
            try store.upsert(updated)
            loadItems()
        } catch {
            print("⚠️ CopyBrain: Failed to toggle pin: \(error)")
        }
    }

    /// Save as snippet
    func saveAsSnippet(_ item: ClipboardItem, name: String) {
        do {
            var updated = item
            updated.isFavorite = true
            updated.snippetName = name
            try store.upsert(updated)
            loadItems()
        } catch {
            print("⚠️ CopyBrain: Failed to save snippet: \(error)")
        }
    }

    /// Mark / unmark an entry as sensitive (masked, not searchable, concealed + auto-cleared on paste).
    func toggleSensitive(_ item: ClipboardItem) {
        guard !item.isMapping, !item.isImage else { return }
        do {
            var updated = item
            updated.isSensitive.toggle()
            try store.upsert(updated)
            loadItems()
        } catch {
            print("⚠️ CopyBrain: Failed to toggle sensitive: \(error)")
        }
    }

    /// Delete an item
    func deleteItem(_ item: ClipboardItem) {
        guard !item.isMapping else { return }
        do {
            try store.delete(id: item.id)
            loadItems()
        } catch {
            print("⚠️ CopyBrain: Failed to delete item: \(error)")
        }
    }

    /// Open the smart-paste transform picker for the highlighted text item.
    func beginTransform() {
        guard selectedIndex >= 0, selectedIndex < filteredItems.count else { return }
        beginTransform(for: filteredItems[selectedIndex])
    }

    /// Open the smart-paste transform picker for a specific item (⌥↵ or ⌥-click).
    /// Images use their OCR text; if it isn't ready yet it is recognized on demand.
    func beginTransform(for item: ClipboardItem) {
        guard !item.isSensitive else { return }
        transformSource = item
        transformIndex = 0
        isRecognizingText = false

        guard item.isImage else {
            transformOptions = TextTransform.applicable(to: item.content)
                .map { TransformOption(id: $0.transform.id, title: $0.transform.title, output: $0.output) }
            return
        }

        transformOptions = []
        if let text = item.ocrText {
            setImageTransformOptions(text)
        } else if let data = item.imageData {
            isRecognizingText = true
            Task { [weak self] in
                let text = await OCRService.recognizeText(in: data)
                guard let self else { return }
                try? self.store.setOCRText(id: item.id, text: text)
                self.patchOCR(id: item.id, text: text)
                if self.transformSource?.id == item.id {
                    self.isRecognizingText = false
                    self.setImageTransformOptions(text)
                }
            }
        }
    }

    private func setImageTransformOptions(_ text: String) {
        let t = text.trimmedWhitespace
        guard !t.isEmpty else { transformOptions = []; return }
        var options = [TransformOption(id: "ocr", title: "Paste recognized text", output: t)]
        options += TextTransform.applicable(to: t)
            .filter { $0.transform != .plainText }
            .map { TransformOption(id: "ocr-" + $0.transform.id, title: $0.transform.title, output: $0.output) }
        transformOptions = options
    }

    // MARK: - OCR

    /// Recognize text for a freshly saved image in the background so it becomes searchable.
    private func runOCR(for item: ClipboardItem) {
        guard let data = item.imageData else { return }
        Task { [weak self] in
            let text = await OCRService.recognizeText(in: data)
            guard let self else { return }
            try? self.store.setOCRText(id: item.id, text: text)
            self.patchOCR(id: item.id, text: text)
        }
    }

    /// OCR older images that were saved before this feature existed (a few per launch).
    func backfillOCR() {
        guard let pending = try? store.fetchImagesNeedingOCR(limit: 30), !pending.isEmpty else { return }
        Task { [weak self] in
            for item in pending {
                guard let self, let data = item.imageData else { continue }
                let text = await OCRService.recognizeText(in: data)
                try? self.store.setOCRText(id: item.id, text: text)
                self.patchOCR(id: item.id, text: text)
            }
        }
    }

    /// Update OCR text in the in-memory lists without reloading (keeps the selection steady).
    private func patchOCR(id: UUID, text: String) {
        func patch(_ list: inout [ClipboardItem]) {
            if let i = list.firstIndex(where: { $0.id == id }) { list[i].ocrText = text }
        }
        patch(&items); patch(&filteredItems); patch(&favorites); patch(&snippets); patch(&shortcutItems)
    }

    // MARK: - Visual Diff

    /// Text used for comparing: plain content, or recognized text for images.
    private func diffText(_ item: ClipboardItem) -> String? {
        let t = item.isImage ? item.ocrText : item.content
        guard let t, !t.isEmpty else { return nil }
        return t
    }

    /// ⌘D on the highlighted row.
    func toggleCompareSelected() {
        guard selectedIndex >= 0, selectedIndex < filteredItems.count else { return }
        toggleCompare(for: filteredItems[selectedIndex])
    }

    /// First call marks the entry; a call on a second entry opens the diff.
    func toggleCompare(for item: ClipboardItem) {
        guard !item.isSensitive, diffText(item) != nil else { return }
        guard let base = diffBase else { diffBase = item; return }
        if base.id == item.id { diffBase = nil; return }
        guard let l = diffText(base), let r = diffText(item) else { diffBase = nil; return }
        diff = TextDiff(left: l, right: r)
        diffLeftItem = base
        diffRightItem = item
        diffBase = nil
    }

    func closeDiff() {
        diff = nil
        diffLeftItem = nil
        diffRightItem = nil
    }

    func cancelCompare() { diffBase = nil }

    func cancelTransform() {
        transformSource = nil
        transformOptions = []
    }

    func moveTransform(_ delta: Int) {
        guard !transformOptions.isEmpty else { return }
        transformIndex = max(0, min(transformOptions.count - 1, transformIndex + delta))
    }

    /// Delete the currently highlighted row, keeping the selection position.
    func deleteSelectedItem() {
        guard selectedIndex >= 0, selectedIndex < filteredItems.count else { return }
        let index = selectedIndex
        deleteItem(filteredItems[index])
        selectedIndex = min(index, max(filteredItems.count - 1, 0))
    }

    /// Clear all history (keeps favorites)
    func clearHistory() {
        do {
            try store.clearHistory()
            loadItems()
        } catch {
            print("⚠️ CopyBrain: Failed to clear history: \(error)")
        }
    }

    /// Copy content with transformation (text items only)
    func copyTransformed(_ item: ClipboardItem, transform: StringTransform) {
        guard !item.isImage else { return }
        let transformed: String
        switch transform {
        case .jsonEscaped:
            transformed = item.content.jsonEscaped
        case .base64Encoded:
            transformed = item.content.base64Encoded
        case .trimmed:
            transformed = item.content.trimmedWhitespace
        case .original:
            transformed = item.content
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(transformed, forType: .string)
    }

    /// Open URL in browser
    func openURL(_ item: ClipboardItem) {
        guard let url = URL(string: item.content) else { return }
        NSWorkspace.shared.open(url)
    }

    /// Reveal source app in Finder
    func revealSourceApp(_ item: ClipboardItem) {
        guard let bundleId = item.sourceAppBundleId,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else { return }
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: url.path)
    }

    // MARK: - Quick Shortcuts (⌘1-9)

    /// Begin shortcut assignment mode for an item
    func beginAssignShortcut(for item: ClipboardItem) {
        guard !item.isMapping else { return }
        shortcutAssignTarget = item
        isAssigningShortcut = true
    }

    /// Cancel shortcut assignment
    func cancelAssignShortcut() {
        shortcutAssignTarget = nil
        isAssigningShortcut = false
    }

    /// Assign a shortcut number (1-9) to the target item
    func assignShortcut(_ number: Int) {
        guard let target = shortcutAssignTarget, number >= 1, number <= 9 else {
            cancelAssignShortcut()
            return
        }
        do {
            // Clear this shortcut from any other item first
            try store.clearShortcut(number)
            // Assign to target
            var updated = target
            updated.quickShortcut = number
            updated.isFavorite = true  // Auto-favorite shortcut items so they persist
            try store.upsert(updated)
            loadItems()
        } catch {
            print("⚠️ CopyBrain: Failed to assign shortcut: \(error)")
        }
        cancelAssignShortcut()
    }

    /// Remove shortcut from an item
    func removeShortcut(from item: ClipboardItem) {
        do {
            var updated = item
            updated.quickShortcut = nil
            try store.upsert(updated)
            loadItems()
        } catch {
            print("⚠️ CopyBrain: Failed to remove shortcut: \(error)")
        }
    }

    /// Find the item assigned to a shortcut number (1-9)
    func findShortcutItem(_ number: Int) throws -> ClipboardItem? {
        return try store.findByShortcut(number)
    }

    /// Handle a shortcut key press (⌘1-9) — find and paste the item
    /// Returns true if a shortcut was found and pasted
    func handleShortcutKey(_ number: Int) -> Bool {
        do {
            if let item = try store.findByShortcut(number) {
                pasteItem(item)
                return true
            }
        } catch {
            print("⚠️ CopyBrain: Failed to find shortcut item: \(error)")
        }
        return false
    }

    // MARK: - Keyboard Navigation

    func moveSelectionUp() {
        if selectedIndex > 0 {
            selectedIndex -= 1
        }
    }

    func moveSelectionDown() {
        if selectedIndex < filteredItems.count - 1 {
            selectedIndex += 1
        }
    }

    // MARK: - Cleanup

    func stopMonitoring() {
        monitor.stopMonitoring()
    }

    // MARK: - Types

    enum StringTransform {
        case jsonEscaped
        case base64Encoded
        case trimmed
        case original
    }
}
