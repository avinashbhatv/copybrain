import AppKit
import UniformTypeIdentifiers

// MARK: - ShareService (Preferences → Mappings → Export… / Import…)

@MainActor
final class ShareService {
    static let shared = ShareService()
    private init() {}

    private var store: ClipboardStore?
    private var onChange: (() -> Void)?

    func configure(store: ClipboardStore, onChange: @escaping () -> Void) {
        self.store = store
        self.onChange = onChange
    }

    private var fileType: UTType { UTType(filenameExtension: "json") ?? .json }

    // MARK: Export

    func export() {
        guard let store else { return }
        let prefs = AppPreferences.shared
        let snippets = ((try? store.fetchSnippets()) ?? []).compactMap { item -> (name: String, content: String, sensitive: Bool)? in
            guard let name = item.snippetName, !item.isImage else { return nil }
            return (name, item.content, item.isSensitive)
        }
        let hasSensitive = snippets.contains { $0.sensitive }

        let alert = NSAlert()
        alert.messageText = "Export mappings and snippets"
        alert.informativeText = "\(prefs.mappings.entries.count) mapping(s) and \(snippets.count) snippet(s) will be saved to a file you can share."
        alert.addButton(withTitle: "Export…")
        alert.addButton(withTitle: "Cancel")
        var includeBox: NSButton?
        if hasSensitive {
            let box = NSButton(checkboxWithTitle: "Include sensitive snippets (saved as plain text)", target: nil, action: nil)
            box.state = .off
            alert.accessoryView = box
            includeBox = box
        }
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        let pack = SharePack.make(mappings: prefs.mappings.entries, snippets: snippets,
                                  includeSensitive: includeBox?.state == .on)
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "CopyBrain.copybrain.json"
        panel.allowedContentTypes = [fileType]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try pack.encoded().write(to: url, options: .atomic)
            info("Exported", "\(pack.mappings.count) mapping(s) and \(pack.snippets.count) snippet(s) saved to \(url.lastPathComponent).")
        } catch {
            info("Export failed", error.localizedDescription)
        }
    }

    // MARK: Import

    func importPack() {
        guard let store else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [fileType]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let pack = try SharePack.decode(Data(contentsOf: url))
            let prefs = AppPreferences.shared

            let m = SharePack.mergeMappings(existingText: prefs.mappingsText, incoming: pack.mappings)
            if m.added > 0 { prefs.mappingsText = m.text }

            let existing = ((try? store.fetchSnippets()) ?? []).compactMap { i in i.snippetName.map { ($0, i.content) } }
            let s = SharePack.mergeSnippets(existing: existing.map { (name: $0.0, content: $0.1) }, incoming: pack.snippets)
            for snip in s.toAdd {
                var item = ClipboardItem(content: snip.content, snippetName: snip.name)
                item.isFavorite = true
                item.isSensitive = snip.sensitive
                try store.upsert(item)
            }
            onChange?()
            info("Imported",
                 "Mappings: \(m.added) added, \(m.skipped) skipped (already there).\nSnippets: \(s.toAdd.count) added, \(s.skipped) skipped.")
        } catch {
            info("Import failed", error.localizedDescription)
        }
    }

    private func info(_ title: String, _ text: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.runModal()
    }
}
