import Foundation
import CryptoKit

// MARK: - TextMappings

/// User-defined `key=value` shortcuts (one per line). Typing a key in the popup search
/// offers its value for pasting, e.g. `mail=me@example.com` or `url=https://10.0.0.1/a/very/long/path`.
///
/// Format: `key=value` per line, split on the FIRST `=` (values may contain `=`).
/// Lines starting with `#` and blank lines are ignored. Use `\n` in a value for a line break.
struct TextMappings {

    struct Entry: Equatable {
        let key: String
        let value: String
        let line: Int
    }

    let entries: [Entry]
    /// 1-based line numbers that are neither blank, a comment, nor valid `key=value`.
    let invalidLines: [Int]
    /// Keys defined more than once (the first definition wins).
    let duplicateKeys: [String]

    init(text: String) {
        var entries: [Entry] = []
        var invalid: [Int] = []
        var seen = Set<String>()
        var dups: [String] = []

        for (index, raw) in text.components(separatedBy: .newlines).enumerated() {
            let lineNo = index + 1
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            guard let eq = line.firstIndex(of: "=") else { invalid.append(lineNo); continue }
            let key = line[..<eq].trimmingCharacters(in: .whitespaces)
            let value = line[line.index(after: eq)...]
                .trimmingCharacters(in: .whitespaces)
                .replacingOccurrences(of: "\\n", with: "\n")
            guard !key.isEmpty, !value.isEmpty else { invalid.append(lineNo); continue }

            let folded = key.lowercased()
            if seen.contains(folded) {
                if !dups.contains(folded) { dups.append(folded) }
                continue
            }
            seen.insert(folded)
            entries.append(Entry(key: key, value: value, line: lineNo))
        }
        self.entries = entries
        self.invalidLines = invalid
        self.duplicateKeys = dups
    }

    /// Entries whose key equals the query (first) or starts with it, case-insensitive.
    func matches(_ query: String) -> [Entry] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return [] }
        let exact = entries.filter { $0.key.lowercased() == q }
        let prefixed = entries
            .filter { $0.key.lowercased() != q && $0.key.lowercased().hasPrefix(q) }
            .sorted { $0.key.lowercased() < $1.key.lowercased() }
        return exact + prefixed
    }

    /// A transient clipboard item for showing a mapping in the list (never saved).
    static func item(for entry: Entry) -> ClipboardItem {
        let digest = Insecure.MD5.hash(data: Data(("mapping:" + entry.key.lowercased()).utf8))
        let bytes = Array(digest)
        let id = UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                             bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
        var item = ClipboardItem(id: id, content: entry.value, contentType: .plainText, snippetName: entry.key)
        item.isMapping = true
        return item
    }
}
