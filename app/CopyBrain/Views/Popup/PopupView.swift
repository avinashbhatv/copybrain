import SwiftUI

// MARK: - PopupView

/// The main popup window that appears when Shift+Cmd+V is pressed.
/// Shows search bar, clipboard history list with keyboard navigation.
struct PopupView: View {
    @ObservedObject var viewModel: ClipboardViewModel
    @FocusState private var isSearchFocused: Bool
    /// Called when user selects an item to paste (via click or Enter).
    /// The closure receives the item to paste. Pass nil to just dismiss without pasting.
    var onPasteItem: (ClipboardItem) -> Void
    /// Called when the user picks a smart-paste transform (item, transformed text).
    var onPasteTransformed: (ClipboardItem, String) -> Void
    /// Called to dismiss without pasting (e.g. Escape)
    var onDismiss: () -> Void

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                // Header
                headerView

                Divider()

                // Search bar
                searchBar

                Divider()

                // Quick shortcuts bar (⌘1-9)
                if !viewModel.shortcutItems.isEmpty {
                    shortcutsBar
                    Divider()
                }

                // Favorites section (expandable)
                if !viewModel.favorites.isEmpty {
                    favoritesSection
                    Divider()
                }

                // Items list
                if viewModel.filteredItems.isEmpty {
                    emptyState
                } else {
                    itemsList
                }

                Divider()

                if viewModel.diffBase != nil {
                    compareBanner
                }

                // Footer (never squeezed out by the list)
                footerView
                    .layoutPriority(1)
            }

            // Shortcut assignment overlay
            if viewModel.isAssigningShortcut {
                shortcutAssignmentOverlay
            }

            // Smart paste transform picker (⌥↵)
            if viewModel.isChoosingTransform {
                transformOverlay
            }

            // Visual diff
            if viewModel.isShowingDiff {
                diffOverlay
            }
        }
        .frame(width: 520, height: 520)
        .ignoresSafeArea()
        .background(VisualEffectView(material: .popover, blendingMode: .behindWindow))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
        // The panel isn't key yet when the view first appears — focus the search field once it is.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            isSearchFocused = true
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { isSearchFocused = true }
            isSearchFocused = true
            viewModel.searchQuery = ""
            viewModel.selectedIndex = 0
            viewModel.loadItems()
        }
    }

    /// Click handler: ⌥-click opens the smart-paste transform picker, plain click pastes.
    private func pickItem(_ item: ClipboardItem) {
        if NSEvent.modifierFlags.contains(.option) {
            viewModel.beginTransform(for: item)
        } else {
            onPasteItem(item)
        }
    }

    // MARK: - Header (draggable area)

    private var headerView: some View {
        VStack(spacing: 0) {
            // Drag handle indicator
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.secondary.opacity(0.35))
                .frame(width: 36, height: 4)
                .padding(.top, 8)
                .padding(.bottom, 4)

            HStack {
                Image(systemName: "brain.head.profile")
                    .font(.title3)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.purple, .blue],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Text("CopyBrain")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.primary)
                Spacer()
                Text("\(viewModel.filteredItems.count) items")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
    }

    // MARK: - Search Bar

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            TextField("Search clipboard history…", text: $viewModel.searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .focused($isSearchFocused)
            if !viewModel.searchQuery.isEmpty {
                Button(action: { viewModel.searchQuery = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - Favorites Section

    private var favoritesSection: some View {
        DisclosureGroup(
            isExpanded: $viewModel.isShowingFavorites,
            content: {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(viewModel.favorites) { item in
                            FavoriteChipView(item: item) {
                                pickItem(item)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                }
            },
            label: {
                HStack {
                    Image(systemName: "star.fill")
                        .foregroundColor(.yellow)
                        .font(.caption)
                    Text("Favorites (\(viewModel.favorites.count))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        )
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
    }

    // MARK: - Items List

    private var itemsList: some View {
        ScrollViewReader { proxy in
            List(Array(viewModel.filteredItems.enumerated()), id: \.element.id) { index, item in
                ClipboardItemRow(
                    item: item,
                    isSelected: index == viewModel.selectedIndex,
                    onSelect: {
                        pickItem(item)
                    },
                    onFavorite: { viewModel.toggleFavorite(item) },
                    onPin: { viewModel.togglePin(item) },
                    onDelete: { viewModel.deleteItem(item) },
                    onCopyJSON: { viewModel.copyTransformed(item, transform: .jsonEscaped) },
                    onCopyBase64: { viewModel.copyTransformed(item, transform: .base64Encoded) },
                    onTrim: { viewModel.copyTransformed(item, transform: .trimmed) },
                    onOpenURL: item.isURL ? { viewModel.openURL(item) } : nil,
                    onRevealSource: item.sourceAppBundleId != nil ? { viewModel.revealSourceApp(item) } : nil,
                    onAssignShortcut: { viewModel.beginAssignShortcut(for: item) },
                    onRemoveShortcut: item.quickShortcut != nil ? { viewModel.removeShortcut(from: item) } : nil,
                    isCompareBase: viewModel.diffBase?.id == item.id,
                    onCompare: { viewModel.toggleCompare(for: item) },
                    onToggleSensitive: { viewModel.toggleSensitive(item) }
                )
                .id(item.id)
                .listRowInsets(EdgeInsets(top: 2, leading: 8, bottom: 2, trailing: 8))
                .listRowBackground(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(index == viewModel.selectedIndex ? Color.accentColor.opacity(0.2) : Color.clear)
                )
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .onChange(of: viewModel.selectedIndex) { newIndex in
                if newIndex >= 0 && newIndex < viewModel.filteredItems.count {
                    withAnimation(.easeInOut(duration: 0.1)) {
                        proxy.scrollTo(viewModel.filteredItems[newIndex].id, anchor: .center)
                    }
                }
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "brain.head.profile")
                .font(.system(size: 40))
                .foregroundColor(.secondary.opacity(0.5))
            Text(viewModel.searchQuery.isEmpty ? "No clipboard history yet" : "No results found")
                .font(.subheadline)
                .foregroundColor(.secondary)
            Text(viewModel.searchQuery.isEmpty ? "Copy something to get started!" : "Try a different search term")
                .font(.caption)
                .foregroundColor(.secondary.opacity(0.7))
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Quick Shortcuts Bar

    private var shortcutsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 10))
                    .foregroundColor(.accentColor)
                Text("Quick:")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.secondary)

                ForEach(viewModel.shortcutItems) { item in
                    Button(action: {
                        pickItem(item)
                    }) {
                        HStack(spacing: 3) {
                            Text("⌘\(item.quickShortcut ?? 0)")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Color.accentColor)
                                .clipShape(RoundedRectangle(cornerRadius: 3))
                            if item.isImage, let nsImage = item.nsImage {
                                Image(nsImage: nsImage)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 16, height: 16)
                                    .clipShape(RoundedRectangle(cornerRadius: 2))
                            } else {
                                Text(item.snippetName ?? (item.isSensitive ? "••••••" : String(item.content.prefix(20))))
                                    .font(.system(size: 11))
                                    .lineLimit(1)
                                    .frame(maxWidth: 100)
                            }
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.secondary.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.plain)
                    .help("⌘\(item.quickShortcut ?? 0): \(item.preview)")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
    }

    // MARK: - Transform Overlay

    private var transformEmptyMessage: String {
        if viewModel.isRecognizingText { return "Recognizing text in image…" }
        if viewModel.transformSource?.isImage == true { return "No text found in this image." }
        return "No transforms apply to this text."
    }

    private func transformRow(index: Int, option: ClipboardViewModel.TransformOption) -> some View {
        let isCurrent = index == viewModel.transformIndex
        let preview = String(option.output.prefix(60)).replacingOccurrences(of: "\n", with: " ⏎ ")
        return HStack(spacing: 8) {
            Text(index < 9 ? "\(index + 1)" : "")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .frame(width: 16)
                .foregroundColor(.secondary)
            VStack(alignment: .leading, spacing: 1) {
                Text(option.title)
                    .font(.system(size: 12, weight: .medium))
                Text(preview)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(isCurrent ? Color.accentColor.opacity(0.25) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .id(index)
        .onTapGesture {
            guard let source = viewModel.transformSource else { return }
            let text = option.output
            viewModel.cancelTransform()
            onPasteTransformed(source, text)
        }
    }

    private var transformList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(Array(viewModel.transformOptions.enumerated()), id: \.element.id) { index, option in
                        transformRow(index: index, option: option)
                    }
                }
            }
            .frame(maxHeight: 280)
            .onChange(of: viewModel.transformIndex) { newValue in
                proxy.scrollTo(newValue)
            }
        }
    }

    private var transformOverlay: some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 10) {
                Text(viewModel.transformSource?.isImage == true ? "Paste image text as…" : "Paste as…")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.primary)

                if viewModel.transformOptions.isEmpty {
                    Text(transformEmptyMessage)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                } else {
                    transformList
                }

                Text("↑↓ choose   ↵ paste   1-9 quick pick   Esc cancel")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
            .padding(20)
            .frame(width: 400)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(nsColor: .windowBackgroundColor).opacity(0.97))
                    .shadow(radius: 20)
            )
        }
    }

    // MARK: - Diff Overlay

    private static let removedColor = Color.red
    private static let addedColor = Color.green

    private func attributed(_ spans: [TextDiff.Span], highlight: Color) -> AttributedString {
        var out = AttributedString()
        for span in spans {
            var piece = AttributedString(span.text)
            if span.highlighted { piece.backgroundColor = highlight.opacity(0.45) }
            out.append(piece)
        }
        return out
    }

    private func diffCell(number: Int?, spans: [TextDiff.Span], kind: TextDiff.Kind, isLeft: Bool) -> some View {
        let tint: Color = isLeft ? Self.removedColor : Self.addedColor
        let hasChange = kind != .same && number != nil
        return HStack(alignment: .top, spacing: 4) {
            Text(number.map(String.init) ?? "")
                .font(.system(size: 9, design: .monospaced))
                .foregroundColor(.secondary)
                .frame(width: 22, alignment: .trailing)
            Text(attributed(spans, highlight: tint))
                .font(.system(size: 10.5, design: .monospaced))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 1)
        .padding(.horizontal, 3)
        .background(hasChange ? tint.opacity(0.14) : (number == nil ? Color.primary.opacity(0.05) : Color.clear))
    }

    private func diffRow(_ row: TextDiff.Row) -> some View {
        HStack(alignment: .top, spacing: 1) {
            diffCell(number: row.leftNumber, spans: row.leftSpans, kind: row.kind, isLeft: true)
            diffCell(number: row.rightNumber, spans: row.rightSpans, kind: row.kind, isLeft: false)
        }
    }

    private func diffTitle(_ label: String, _ item: ClipboardItem?) -> String {
        guard let item else { return label }
        let source = item.sourceAppName.map { " · \($0)" } ?? ""
        return "\(label)\(source) · \(item.relativeTime)"
    }

    private func diffButton(_ key: String, _ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(key)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .padding(.horizontal, 4)
                    .background(Color.secondary.opacity(0.25))
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                Text(title).font(.system(size: 11))
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    private var diffOverlay: some View {
        let diff = viewModel.diff
        return VStack(spacing: 0) {
            HStack {
                Text("Compare")
                    .font(.system(size: 15, weight: .bold))
                if let diff {
                    if diff.isIdentical {
                        Text("Identical").font(.system(size: 11)).foregroundColor(.green)
                    } else {
                        Text("\(diff.changedCount) changed · \(diff.addedCount) added · \(diff.removedCount) removed")
                            .font(.system(size: 11)).foregroundColor(.secondary)
                    }
                }
                Spacer()
                Text("Esc to close").font(.system(size: 10)).foregroundColor(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.top, 14)
            .padding(.bottom, 6)

            HStack(spacing: 1) {
                Text(diffTitle("A", viewModel.diffLeftItem))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(diffTitle("B", viewModel.diffRightItem))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(.secondary)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.bottom, 4)

            Divider()

            ScrollView {
                LazyVStack(spacing: 0) {
                    if let diff {
                        ForEach(diff.rows) { row in diffRow(row) }
                    }
                }
            }

            Divider()

            HStack(spacing: 6) {
                Text("Paste:").font(.system(size: 11)).foregroundColor(.secondary)
                diffButton("1", "A") { pasteDiff(.left) }
                diffButton("2", "B") { pasteDiff(.right) }
                diffButton("3", "Merged") { pasteDiff(.merged) }
                diffButton("4", "Diff") { pasteDiff(.unified) }
                Spacer()
            }
            .padding(10)
        }
        .frame(width: 520, height: 520)
        .background(
            Rectangle().fill(Color(nsColor: .windowBackgroundColor).opacity(0.98))
        )
    }

    enum DiffPasteChoice { case left, right, merged, unified }

    private func pasteDiff(_ choice: DiffPasteChoice) {
        guard let diff = viewModel.diff, let anchor = viewModel.diffLeftItem else { return }
        let text: String
        switch choice {
        case .left: text = diff.left
        case .right: text = diff.right
        case .merged: text = diff.mergedText
        case .unified: text = diff.unifiedText
        }
        viewModel.closeDiff()
        onPasteTransformed(anchor, text)
    }

    // MARK: - Compare banner

    private var compareBanner: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.left.arrow.right")
            Text("Comparing — choose another entry and press ⌘D (Esc to cancel)")
                .lineLimit(1)
        }
        .font(.system(size: 10, weight: .medium))
        .foregroundColor(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(Color(red: 0.0, green: 0.35, blue: 0.85))
    }

    // MARK: - Shortcut Assignment Overlay

    private var shortcutAssignmentOverlay: some View {
        ZStack {
            Color.black.opacity(0.5)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "keyboard")
                    .font(.system(size: 36))
                    .foregroundColor(.accentColor)

                Text("Assign Quick Shortcut")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.primary)

                if let target = viewModel.shortcutAssignTarget {
                    if target.isImage, let nsImage = target.nsImage {
                        Image(nsImage: nsImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxWidth: 120, maxHeight: 80)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
                            )
                    } else {
                        Text("\"" + String(target.content.prefix(50)) + "\"")
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundColor(.primary.opacity(0.8))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                    }
                }

                Text("Press a number key  1  through  9")
                    .font(.system(size: 14))
                    .foregroundColor(.primary.opacity(0.9))

                HStack(spacing: 8) {
                    ForEach(1...9, id: \.self) { num in
                        let isUsed = viewModel.shortcutItems.contains(where: { $0.quickShortcut == num })
                        Text("\(num)")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .frame(width: 32, height: 32)
                            .background(isUsed ? Color.orange.opacity(0.6) : Color.primary.opacity(0.15))
                            .foregroundColor(.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }

                Text("Orange = already assigned (will be reassigned)")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)

                Button("Cancel (Esc)") {
                    viewModel.cancelAssignShortcut()
                }
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .padding(.top, 4)
            }
            .padding(32)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(nsColor: .controlBackgroundColor).opacity(0.95))
                    .shadow(radius: 20)
            )
        }
    }

    // MARK: - Footer

    private var footerView: some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                KeyHintView(keys: ["↑", "↓"], label: "Nav")
                KeyHintView(keys: ["↵"], label: "Paste")
                KeyHintView(keys: ["⌥", "↵"], label: "Transform")
                KeyHintView(keys: ["⌘", "D"], label: "Diff")
                KeyHintView(keys: ["⌫"], label: "Delete")
                KeyHintView(keys: ["⌘", "1-9"], label: "Quick")
                KeyHintView(keys: ["Esc"], label: "Close")
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity)
            HStack {
                Spacer()
                // White on a solid blue pill: readable on any background in light, dark and system themes
                Text("© 2026 - Avinash Bhat")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color(red: 0.0, green: 0.35, blue: 0.85)))
                Spacer()
                if !PasteService.hasAccessibilityPermission {
                    Button("Grant Access") {
                        PasteService.requestAccessibilityPermission()
                    }
                    .font(.caption)
                    .foregroundColor(.orange)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - KeyHintView

struct KeyHintView: View {
    let keys: [String]
    let label: String

    var body: some View {
        HStack(spacing: 2) {
            ForEach(keys, id: \.self) { key in
                Text(key)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.2))
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            }
            Text(label)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - Visual Effect View (NSVisualEffectView wrapper)

struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}
