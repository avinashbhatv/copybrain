import Foundation

// MARK: - SharePack

/// A shareable file (`.copybrain.json`) holding mappings and snippets, so a team can hand each
/// other the same set. Pure data + merge rules; file dialogs live in ShareService.
struct SharePack: Codable, Equatable {

    static let formatName = "copybrain-share"
    static let currentVersion = 1

    struct Mapping: Codable, Equatable {
        var key: String
        var value: String
    }

    struct Snippet: Codable, Equatable {
        var name: String
        var content: String
        var sensitive: Bool = false
    }

    var format: String = SharePack.formatName
    var version: Int = SharePack.currentVersion
    var exportedAt: Date = Date()
    var mappings: [Mapping] = []
    var snippets: [Snippet] = []

    enum PackError: LocalizedError {
        case notAPack, newerVersion(Int)
        var errorDescription: String? {
            switch self {
            case .notAPack: return "This file isn't a CopyBrain share file."
            case .newerVersion(let v): return "This file was made by a newer CopyBrain (format version \(v)). Update CopyBrain and try again."
            }
        }
    }

    // MARK: Encode / decode

    func encoded() throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return try e.encode(self)
    }

    static func decode(_ data: Data) throws -> SharePack {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        guard let pack = try? d.decode(SharePack.self, from: data), pack.format == formatName else { throw PackError.notAPack }
        guard pack.version <= currentVersion else { throw PackError.newerVersion(pack.version) }
        return pack
    }

    // MARK: Build (export)

    /// Snippets marked sensitive are left out unless `includeSensitive` is true.
    static func make(mappings: [TextMappings.Entry], snippets: [(name: String, content: String, sensitive: Bool)],
                     includeSensitive: Bool) -> SharePack {
        var pack = SharePack()
        pack.mappings = mappings.map { Mapping(key: $0.key, value: $0.value) }
        pack.snippets = snippets
            .filter { includeSensitive || !$0.sensitive }
            .map { Snippet(name: $0.name, content: $0.content, sensitive: $0.sensitive) }
        return pack
    }

    // MARK: Merge (import)

    struct MappingMerge: Equatable { var text: String; var added: Int; var skipped: Int }

    /// Appends mappings whose key isn't defined yet (case-insensitive). Existing keys always win.
    static func mergeMappings(existingText: String, incoming: [Mapping]) -> MappingMerge {
        var known = Set(TextMappings(text: existingText).entries.map { $0.key.lowercased() })
        var lines: [String] = []
        var skipped = 0
        for m in incoming {
            let key = m.key.trimmingCharacters(in: .whitespacesAndNewlines)
            let value = m.value.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\n", with: "\\n")
            if key.isEmpty || key.contains("=") || key.contains("\n") || key.hasPrefix("#") || value.isEmpty
                || known.contains(key.lowercased()) { skipped += 1; continue }
            known.insert(key.lowercased())
            lines.append("\(key)=\(value)")
        }
        guard !lines.isEmpty else { return MappingMerge(text: existingText, added: 0, skipped: skipped) }
        var text = existingText
        if !text.isEmpty && !text.hasSuffix("\n") { text += "\n" }
        text += lines.joined(separator: "\n") + "\n"
        return MappingMerge(text: text, added: lines.count, skipped: skipped)
    }

    struct SnippetMerge: Equatable { var toAdd: [Snippet]; var skipped: Int }

    /// Skips snippets that already exist (same name and content). A name that exists with different
    /// content is imported as "Name (imported)" so nothing is overwritten.
    static func mergeSnippets(existing: [(name: String, content: String)], incoming: [Snippet]) -> SnippetMerge {
        var byName: [String: Set<String>] = [:]
        for e in existing { byName[e.name.lowercased(), default: []].insert(e.content) }
        var toAdd: [Snippet] = []
        var skipped = 0
        for s in incoming {
            let name = s.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, !s.content.isEmpty else { skipped += 1; continue }
            var finalName = name
            if let contents = byName[name.lowercased()] {
                if contents.contains(s.content) { skipped += 1; continue }
                finalName = name + " (imported)"
                if byName[finalName.lowercased()]?.contains(s.content) == true { skipped += 1; continue }
            }
            byName[finalName.lowercased(), default: []].insert(s.content)
            var copy = s; copy.name = finalName
            toAdd.append(copy)
        }
        return SnippetMerge(toAdd: toAdd, skipped: skipped)
    }
}
