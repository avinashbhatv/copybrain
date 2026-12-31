import Foundation

// MARK: - TextDiff

/// Side-by-side line diff with word-level highlights inside changed lines.
struct TextDiff {

    struct Span: Equatable {
        let text: String
        let highlighted: Bool
    }

    enum Kind { case same, removed, added, changed }

    struct Row: Identifiable {
        let id: Int
        let kind: Kind
        let leftNumber: Int?
        let rightNumber: Int?
        let leftSpans: [Span]
        let rightSpans: [Span]
        var leftText: String? { leftNumber == nil ? nil : leftSpans.map(\.text).joined() }
        var rightText: String? { rightNumber == nil ? nil : rightSpans.map(\.text).joined() }
    }

    let rows: [Row]
    let left: String
    let right: String

    var removedCount: Int { rows.filter { $0.kind == .removed }.count }
    var addedCount: Int { rows.filter { $0.kind == .added }.count }
    var changedCount: Int { rows.filter { $0.kind == .changed }.count }
    var isIdentical: Bool { rows.allSatisfy { $0.kind == .same } }

    // MARK: Build

    init(left: String, right: String) {
        self.left = left
        self.right = right

        let a = TextDiff.splitLines(left)
        let b = TextDiff.splitLines(right)
        let diff = b.difference(from: a)

        var removals = Set<Int>()
        var insertions = Set<Int>()
        for change in diff {
            switch change {
            case .remove(let offset, _, _): removals.insert(offset)
            case .insert(let offset, _, _): insertions.insert(offset)
            }
        }

        var rows: [Row] = []
        var i = 0, j = 0

        func add(_ kind: Kind, _ l: Int?, _ r: Int?, _ ls: [Span], _ rs: [Span]) {
            rows.append(Row(id: rows.count, kind: kind, leftNumber: l, rightNumber: r, leftSpans: ls, rightSpans: rs))
        }

        while i < a.count || j < b.count {
            var rem: [(Int, String)] = []
            var ins: [(Int, String)] = []
            while i < a.count, removals.contains(i) { rem.append((i, a[i])); i += 1 }
            while j < b.count, insertions.contains(j) { ins.append((j, b[j])); j += 1 }

            if !rem.isEmpty || !ins.isEmpty {
                let paired = min(rem.count, ins.count)
                for k in 0..<paired {
                    let (ls, rs) = TextDiff.wordSpans(rem[k].1, ins[k].1)
                    add(.changed, rem[k].0 + 1, ins[k].0 + 1, ls, rs)
                }
                for k in paired..<rem.count {
                    add(.removed, rem[k].0 + 1, nil, [Span(text: rem[k].1, highlighted: true)], [])
                }
                for k in paired..<ins.count {
                    add(.added, nil, ins[k].0 + 1, [], [Span(text: ins[k].1, highlighted: true)])
                }
            } else if i < a.count, j < b.count {
                add(.same, i + 1, j + 1, [Span(text: a[i], highlighted: false)], [Span(text: b[j], highlighted: false)])
                i += 1; j += 1
            } else {
                break
            }
        }
        self.rows = rows
    }

    // MARK: Output for pasting

    /// All lines from both sides: unchanged once, removed (A) lines then added (B) lines.
    var mergedText: String {
        var out: [String] = []
        for r in rows {
            switch r.kind {
            case .same: out.append(r.rightText ?? "")
            case .removed: out.append(r.leftText ?? "")
            case .added: out.append(r.rightText ?? "")
            case .changed:
                out.append(r.leftText ?? "")
                out.append(r.rightText ?? "")
            }
        }
        return out.joined(separator: "\n")
    }

    /// Unified-style diff: "  same", "- only in A", "+ only in B".
    var unifiedText: String {
        var out: [String] = []
        for r in rows {
            switch r.kind {
            case .same: out.append("  " + (r.leftText ?? ""))
            case .removed: out.append("- " + (r.leftText ?? ""))
            case .added: out.append("+ " + (r.rightText ?? ""))
            case .changed:
                out.append("- " + (r.leftText ?? ""))
                out.append("+ " + (r.rightText ?? ""))
            }
        }
        return out.joined(separator: "\n")
    }

    // MARK: Helpers

    static func splitLines(_ s: String) -> [String] {
        s.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
    }

    /// Words, whitespace runs and single punctuation characters.
    static func tokens(_ s: String) -> [String] {
        var result: [String] = []
        var current = ""
        var currentIsWord: Bool?
        for ch in s {
            let isWord = ch.isLetter || ch.isNumber || ch == "_"
            let isSpace = ch.isWhitespace
            if isWord || isSpace {
                let kindWord = isWord
                if currentIsWord == kindWord { current.append(ch) }
                else {
                    if !current.isEmpty { result.append(current) }
                    current = String(ch); currentIsWord = kindWord
                }
            } else {
                if !current.isEmpty { result.append(current); current = ""; currentIsWord = nil }
                result.append(String(ch))
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    static func wordSpans(_ l: String, _ r: String) -> ([Span], [Span]) {
        let a = tokens(l), b = tokens(r)
        let diff = b.difference(from: a)
        var removed = Set<Int>(), inserted = Set<Int>()
        for c in diff {
            switch c {
            case .remove(let o, _, _): removed.insert(o)
            case .insert(let o, _, _): inserted.insert(o)
            }
        }
        func build(_ t: [String], _ marked: Set<Int>) -> [Span] {
            var spans: [Span] = []
            for (idx, tok) in t.enumerated() {
                let h = marked.contains(idx)
                if let last = spans.last, last.highlighted == h {
                    spans[spans.count - 1] = Span(text: last.text + tok, highlighted: h)
                } else {
                    spans.append(Span(text: tok, highlighted: h))
                }
            }
            return spans
        }
        return (build(a, removed), build(b, inserted))
    }
}
