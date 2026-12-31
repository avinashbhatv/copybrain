import Foundation
import AppKit

// MARK: - ClipboardItem Model

/// Represents a single clipboard entry stored in CopyBrain.
/// Supports plain text, URLs, and images.
struct ClipboardItem: Identifiable, Equatable, Hashable, Codable {
    let id: UUID
    var content: String
    var contentType: ContentType
    var timestamp: Date
    var sourceAppBundleId: String?
    var sourceAppName: String?
    var isFavorite: Bool
    var isPinned: Bool
    var snippetName: String?
    /// Quick shortcut key (1-9). When popup is open, pressing ⌘+<number> pastes this item instantly.
    var quickShortcut: Int?
    /// Raw image data (PNG) for image clipboard items. Stored in SQLite as BLOB.
    var imageData: Data?
    /// SHA-256 hash of image data for deduplication.
    var imageHash: String?
    /// Text recognized in an image (OCR). nil = not processed yet, "" = no text found.
    var ocrText: String?
    /// True for transient entries created from Preferences → Mappings. Never stored.
    var isMapping: Bool = false
    /// Marked sensitive: masked in lists, excluded from search, pasted as concealed and auto-cleared.
    var isSensitive: Bool = false

    enum ContentType: String, Codable, CaseIterable {
        case plainText = "plain_text"
        case url = "url"
        case image = "image"
    }

    init(
        id: UUID = UUID(),
        content: String,
        contentType: ContentType = .plainText,
        timestamp: Date = Date(),
        sourceAppBundleId: String? = nil,
        sourceAppName: String? = nil,
        isFavorite: Bool = false,
        isPinned: Bool = false,
        snippetName: String? = nil,
        quickShortcut: Int? = nil,
        imageData: Data? = nil,
        imageHash: String? = nil,
        ocrText: String? = nil,
        isSensitive: Bool = false
    ) {
        self.id = id
        self.content = content
        self.contentType = contentType
        self.timestamp = timestamp
        self.sourceAppBundleId = sourceAppBundleId
        self.sourceAppName = sourceAppName
        self.isFavorite = isFavorite
        self.isPinned = isPinned
        self.snippetName = snippetName
        self.quickShortcut = quickShortcut
        self.imageData = imageData
        self.imageHash = imageHash
        self.ocrText = ocrText
        self.isSensitive = isSensitive
    }

    /// Display string for the shortcut badge
    var shortcutLabel: String? {
        guard let num = quickShortcut else { return nil }
        return "⌘\(num)"
    }

    /// Detect if the content is a URL
    var isURL: Bool {
        contentType == .url || URL(string: content)?.scheme != nil
    }

    /// Whether this item is an image
    var isImage: Bool {
        contentType == .image
    }

    /// Get NSImage from stored image data
    var nsImage: NSImage? {
        guard let data = imageData else { return nil }
        return NSImage(data: data)
    }

    /// Truncated preview for display
    var preview: String {
        if contentType == .image {
            return "📷 Image"
        }
        if isSensitive { return "••••••••" }
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count > 120 {
            return String(trimmed.prefix(120)) + "…"
        }
        return trimmed
    }

    /// Relative time string
    var relativeTime: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: timestamp, relativeTo: Date())
    }

    /// Image dimensions description
    var imageSizeDescription: String? {
        guard let image = nsImage else { return nil }
        let w = Int(image.size.width)
        let h = Int(image.size.height)
        return "\(w)×\(h)"
    }

    /// Human-readable file size of image data
    var imageFileSizeDescription: String? {
        guard let data = imageData else { return nil }
        let bytes = data.count
        if bytes < 1024 {
            return "\(bytes) B"
        } else if bytes < 1024 * 1024 {
            return String(format: "%.1f KB", Double(bytes) / 1024.0)
        } else {
            return String(format: "%.1f MB", Double(bytes) / (1024.0 * 1024.0))
        }
    }
}
