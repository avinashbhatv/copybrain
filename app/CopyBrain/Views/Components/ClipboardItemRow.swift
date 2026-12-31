import SwiftUI

// MARK: - ClipboardItemRow

/// A single row in the clipboard history list.
/// Supports text, URL, and image items with thumbnails.
struct ClipboardItemRow: View {
    let item: ClipboardItem
    let isSelected: Bool
    let onSelect: () -> Void
    let onFavorite: () -> Void
    let onPin: () -> Void
    let onDelete: () -> Void
    let onCopyJSON: () -> Void
    let onCopyBase64: () -> Void
    let onTrim: () -> Void
    let onOpenURL: (() -> Void)?
    let onRevealSource: (() -> Void)?
    let onAssignShortcut: () -> Void
    let onRemoveShortcut: (() -> Void)?
    var isCompareBase: Bool = false
    var onCompare: (() -> Void)? = nil
    var onToggleSensitive: (() -> Void)? = nil

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 10) {
            // Content type icon or image thumbnail
            contentTypeIcon

            // Main content
            VStack(alignment: .leading, spacing: 3) {
                // Snippet name if available
                if let snippetName = item.snippetName {
                    Text(snippetName)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.accentColor)
                }

                if item.isImage {
                    // Image preview
                    imagePreview
                    if let ocr = item.ocrText?.trimmingCharacters(in: .whitespacesAndNewlines), !ocr.isEmpty {
                        Text("Aa  " + ocr.replacingOccurrences(of: "\n", with: " "))
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                } else {
                    // Text preview
                    Text(item.preview)
                        .font(.system(size: 13, design: .monospaced))
                        .lineLimit(2)
                        .foregroundColor(.primary)
                }

                HStack(spacing: 8) {
                    Text(item.relativeTime)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)

                    if item.isImage {
                        if let sizeDesc = item.imageSizeDescription {
                            Text(sizeDesc)
                                .font(.system(size: 10))
                                .foregroundColor(.secondary.opacity(0.7))
                        }
                        if let fileSize = item.imageFileSizeDescription {
                            Text(fileSize)
                                .font(.system(size: 10))
                                .foregroundColor(.secondary.opacity(0.7))
                        }
                    }

                    if let appName = item.sourceAppName {
                        Text("from \(appName)")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary.opacity(0.7))
                    }
                }
            }

            Spacer()

            // Status badges
            HStack(spacing: 4) {
                if isCompareBase {
                    Text("A")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.purple)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                if let shortcutLabel = item.shortcutLabel {
                    Text(shortcutLabel)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.accentColor)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                if item.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 10))
                        .foregroundColor(.orange)
                }
                if item.isFavorite {
                    Image(systemName: "star.fill")
                        .font(.system(size: 10))
                        .foregroundColor(.yellow)
                }
            }

            // Action buttons (visible on hover)
            if (isHovering || isSelected) && !item.isMapping {
                actionButtons
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { onSelect() }
        .onTapGesture(count: 1) { onSelect() }
        .onHover { hovering in
            isHovering = hovering
        }
        .contextMenu {
            if item.isMapping {
                Button("Paste") { onSelect() }
            } else {
                contextMenuItems
            }
        }
    }

    // MARK: - Image Preview

    private var imagePreview: some View {
        Group {
            if let nsImage = item.nsImage {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxHeight: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Color.secondary.opacity(0.2), lineWidth: 0.5)
                    )
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "photo")
                        .foregroundColor(.secondary)
                    Text("Image (data unavailable)")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    // MARK: - Content Type Icon

    private var contentTypeIcon: some View {
        Group {
            if item.isMapping {
                Image(systemName: "arrow.right.circle.fill")
                    .foregroundColor(.purple)
            } else {
            switch item.contentType {
            case .url:
                Image(systemName: "link")
                    .foregroundColor(.blue)
            case .plainText:
                Image(systemName: "doc.text")
                    .foregroundColor(.secondary)
            case .image:
                Image(systemName: "photo.fill")
                    .foregroundColor(.green)
            }
            }
        }
        .font(.system(size: 14))
        .frame(width: 20)
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        HStack(spacing: 4) {
            Button(action: onFavorite) {
                Image(systemName: item.isFavorite ? "star.fill" : "star")
                    .font(.system(size: 11))
                    .foregroundColor(item.isFavorite ? .yellow : .secondary)
            }
            .buttonStyle(.plain)
            .help(item.isFavorite ? "Remove from favorites" : "Add to favorites")

            Button(action: onPin) {
                Image(systemName: item.isPinned ? "pin.slash" : "pin")
                    .font(.system(size: 11))
                    .foregroundColor(item.isPinned ? .orange : .secondary)
            }
            .buttonStyle(.plain)
            .help(item.isPinned ? "Unpin" : "Pin to top")

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 11))
                    .foregroundColor(.red.opacity(0.7))
            }
            .buttonStyle(.plain)
            .help("Delete")
        }
    }

    // MARK: - Context Menu

    @ViewBuilder
    private var contextMenuItems: some View {
        Button("Paste") { onSelect() }

        Divider()

        Button(item.isFavorite ? "Remove from Favorites" : "Add to Favorites") { onFavorite() }
        Button(item.isPinned ? "Unpin" : "Pin to Top") { onPin() }

        Divider()

        if let onCompare = onCompare, !(item.isImage && (item.ocrText ?? "").isEmpty) {
            Button(isCompareBase ? "Cancel Compare (⌘D)" : "Compare… (⌘D)") { onCompare() }
        }

        if let onToggleSensitive = onToggleSensitive, !item.isImage {
            Button(item.isSensitive ? "Unmark Sensitive" : "Mark as Sensitive") { onToggleSensitive() }
        }

        Button("Assign Quick Shortcut (⌘1-9)…") { onAssignShortcut() }
        if let onRemoveShortcut = onRemoveShortcut {
            Button("Remove Shortcut \(item.shortcutLabel ?? "")") { onRemoveShortcut() }
        }

        if !item.isImage {
            Divider()

            Menu("Developer Actions") {
                Button("Copy as JSON Escaped") { onCopyJSON() }
                Button("Copy as Base64") { onCopyBase64() }
                Button("Copy Trimmed") { onTrim() }
            }
        }

        if let onOpenURL = onOpenURL {
            Button("Open URL in Browser") { onOpenURL() }
        }

        if let onRevealSource = onRevealSource {
            Button("Reveal Source App") { onRevealSource() }
        }

        Divider()

        if item.isImage {
            if let sizeDesc = item.imageSizeDescription {
                Text("Size: \(sizeDesc)")
            }
            if let fileSize = item.imageFileSizeDescription {
                Text("File size: \(fileSize)")
            }
        }

        if let appName = item.sourceAppName {
            Text("Copied from: \(appName)")
        }
        Text("Copied: \(item.relativeTime)")

        Divider()

        Button("Delete", role: .destructive) { onDelete() }
    }
}

// MARK: - FavoriteChipView

/// A compact chip view for favorites in the horizontal scroll area.
struct FavoriteChipView: View {
    let item: ClipboardItem
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 4) {
                if item.isImage {
                    // Show tiny image thumbnail in favorites chip
                    if let nsImage = item.nsImage {
                        Image(nsImage: nsImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 16, height: 16)
                            .clipShape(RoundedRectangle(cornerRadius: 2))
                    } else {
                        Image(systemName: "photo.fill")
                            .font(.system(size: 9))
                            .foregroundColor(.green)
                    }
                } else {
                    Image(systemName: "star.fill")
                        .font(.system(size: 9))
                        .foregroundColor(.yellow)
                }
                Text(item.snippetName ?? item.preview)
                    .font(.system(size: 11))
                    .lineLimit(1)
                    .frame(maxWidth: 120)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.accentColor.opacity(0.1))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(item.isImage ? "Image" : (item.isSensitive ? "Sensitive item" : item.content))
    }
}
