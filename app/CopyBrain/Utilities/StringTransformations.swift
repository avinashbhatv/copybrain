import Foundation

// MARK: - Developer-Friendly String Transformations

extension String {

    /// Escape string for JSON (wraps in quotes, escapes special chars)
    var jsonEscaped: String {
        let data = try? JSONSerialization.data(withJSONObject: self, options: [.fragmentsAllowed])
        if let data = data, let str = String(data: data, encoding: .utf8) {
            return str
        }
        // Fallback manual escape
        let escaped = self
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\r")
            .replacingOccurrences(of: "\t", with: "\\t")
        return "\"\(escaped)\""
    }

    /// Encode to Base64
    var base64Encoded: String {
        Data(self.utf8).base64EncodedString()
    }

    /// Decode from Base64
    var base64Decoded: String? {
        guard let data = Data(base64Encoded: self) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Trim all leading/trailing whitespace and newlines
    var trimmedWhitespace: String {
        self.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Check if string looks like a URL
    var looksLikeURL: Bool {
        guard let url = URL(string: self) else { return false }
        return ["http", "https", "ftp", "ssh"].contains(url.scheme?.lowercased() ?? "")
    }
}

// MARK: - Smart Paste Transforms

/// A transformation the user can apply while pasting (⌥↵ in the popup).
/// `apply` returns nil when the transform doesn't make sense for the input
/// (e.g. JSON formatting of text that isn't JSON), so the UI can hide it.
enum TextTransform: String, CaseIterable, Identifiable {
    case plainText, jsonPretty, jsonMinify, jsonEscape
    case base64Encode, base64Decode, urlEncode, urlDecode
    case camelCase, pascalCase, snakeCase, kebabCase, upperSnakeCase
    case sortLines, sortUniqueLines, uniqueLines
    case upperCase, lowerCase

    var id: String { rawValue }

    var title: String {
        switch self {
        case .plainText: return "Plain text (trim whitespace)"
        case .jsonPretty: return "JSON pretty-print"
        case .jsonMinify: return "JSON minify"
        case .jsonEscape: return "JSON string escape"
        case .base64Encode: return "Base64 encode"
        case .base64Decode: return "Base64 decode"
        case .urlEncode: return "URL encode"
        case .urlDecode: return "URL decode"
        case .camelCase: return "camelCase"
        case .pascalCase: return "PascalCase"
        case .snakeCase: return "snake_case"
        case .kebabCase: return "kebab-case"
        case .upperSnakeCase: return "UPPER_SNAKE_CASE"
        case .sortLines: return "Sort lines"
        case .sortUniqueLines: return "Sort & remove duplicate lines"
        case .uniqueLines: return "Remove duplicate lines (keep order)"
        case .upperCase: return "UPPERCASE"
        case .lowerCase: return "lowercase"
        }
    }

    /// Transforms that produce a different, valid result for `input`.
    static func applicable(to input: String) -> [(transform: TextTransform, output: String)] {
        allCases.compactMap { t in
            guard let out = t.apply(input), out != input else { return nil }
            return (t, out)
        }
    }

    func apply(_ input: String) -> String? {
        switch self {
        case .plainText:
            return input.trimmedWhitespace
        case .jsonPretty:
            return Self.reformatJSON(input, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        case .jsonMinify:
            return Self.reformatJSON(input, options: [.withoutEscapingSlashes])
        case .jsonEscape:
            return input.jsonEscaped
        case .base64Encode:
            return input.base64Encoded
        case .base64Decode:
            let t = input.trimmedWhitespace
            guard !t.isEmpty, let d = t.base64Decoded, !d.isEmpty else { return nil }
            return d
        case .urlEncode:
            return input.addingPercentEncoding(withAllowedCharacters: .urlUnreserved)
        case .urlDecode:
            guard input.contains("%") || input.contains("+") else { return nil }
            return input.replacingOccurrences(of: "+", with: " ").removingPercentEncoding
        case .camelCase:
            let w = Self.words(input)
            guard !w.isEmpty else { return nil }
            return w.enumerated().map { $0.offset == 0 ? $0.element.lowercased() : $0.element.capitalized }.joined()
        case .pascalCase:
            let w = Self.words(input)
            return w.isEmpty ? nil : w.map { $0.capitalized }.joined()
        case .snakeCase:
            let w = Self.words(input)
            return w.isEmpty ? nil : w.map { $0.lowercased() }.joined(separator: "_")
        case .kebabCase:
            let w = Self.words(input)
            return w.isEmpty ? nil : w.map { $0.lowercased() }.joined(separator: "-")
        case .upperSnakeCase:
            let w = Self.words(input)
            return w.isEmpty ? nil : w.map { $0.uppercased() }.joined(separator: "_")
        case .sortLines:
            return Self.mapLines(input) { $0.sorted() }
        case .sortUniqueLines:
            return Self.mapLines(input) { Array(Set($0)).sorted() }
        case .uniqueLines:
            return Self.mapLines(input) { ls in
                var seen = Set<String>()
                return ls.filter { seen.insert($0).inserted }
            }
        case .upperCase:
            return input.uppercased()
        case .lowerCase:
            return input.lowercased()
        }
    }

    // MARK: Helpers

    private static func reformatJSON(_ input: String, options: JSONSerialization.WritingOptions) -> String? {
        let t = input.trimmedWhitespace
        guard t.hasPrefix("{") || t.hasPrefix("["),
              let data = t.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data),
              let out = try? JSONSerialization.data(withJSONObject: obj, options: options) else { return nil }
        return String(data: out, encoding: .utf8)
    }

    /// Apply `f` to the lines of a multi-line input (nil for single-line input).
    private static func mapLines(_ input: String, _ f: ([String]) -> [String]) -> String? {
        let ls = input.components(separatedBy: .newlines)
        return ls.count > 1 ? f(ls).joined(separator: "\n") : nil
    }

    /// Split identifiers/phrases into words: handles spaces, _, -, ., / and camelCase boundaries.
    static func words(_ input: String) -> [String] {
        var spaced = ""
        var prev: Character?
        for ch in input.trimmedWhitespace {
            if let p = prev, ch.isUppercase, (p.isLowercase || p.isNumber) { spaced.append(" ") }
            spaced.append(ch)
            prev = ch
        }
        return spaced
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }
}

extension CharacterSet {
    /// RFC 3986 unreserved characters: safe to leave unescaped in a URL component.
    static let urlUnreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
}
