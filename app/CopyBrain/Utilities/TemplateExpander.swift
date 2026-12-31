import Foundation

// MARK: - TemplateExpander

/// Fills placeholders in snippets and mappings when they are pasted.
///
///     {{date}}            2026-12-31              {{date:dd MMM yyyy}}   31 Dec 2026
///     {{time}}            14:05                   {{time:h:mm a}}        2:05 PM
///     {{datetime}}        2026-12-31 14:05        {{weekday}}            Thursday
///     {{timestamp}}       Unix seconds            {{uuid}}               random UUID
///     {{clipboard}}       current clipboard text
///
/// Unknown placeholders are left untouched. Write `\{{` to keep a literal `{{`.
enum TemplateExpander {

    private static let regex = try! NSRegularExpression(pattern: #"(\\)?\{\{\s*([A-Za-z]+)\s*(?::([^}]*))?\}\}"#)

    static func containsPlaceholders(_ text: String) -> Bool {
        text.contains("{{")
    }

    static func expand(_ text: String,
                       now: Date = Date(),
                       clipboard: @autoclosure () -> String? = nil,
                       uuid: () -> UUID = UUID.init,
                       locale: Locale = Locale(identifier: "en_US_POSIX"),
                       timeZone: TimeZone = .current) -> String {
        guard containsPlaceholders(text) else { return text }

        let ns = text as NSString
        var result = ""
        var cursor = 0
        for m in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            result += ns.substring(with: NSRange(location: cursor, length: m.range.location - cursor))
            cursor = m.range.location + m.range.length

            let whole = ns.substring(with: m.range)
            if m.range(at: 1).location != NSNotFound {            // escaped: \{{name}} → {{name}}
                result += String(whole.dropFirst())
                continue
            }
            let name = ns.substring(with: m.range(at: 2)).lowercased()
            let arg = m.range(at: 3).location != NSNotFound
                ? ns.substring(with: m.range(at: 3)).trimmingCharacters(in: .whitespaces) : nil

            func formatted(_ defaultFormat: String) -> String {
                let f = DateFormatter()
                f.locale = locale; f.timeZone = timeZone
                f.dateFormat = (arg?.isEmpty == false) ? arg! : defaultFormat
                return f.string(from: now)
            }

            switch name {
            case "date":      result += formatted("yyyy-MM-dd")
            case "time":      result += formatted("HH:mm")
            case "datetime":  result += formatted("yyyy-MM-dd HH:mm")
            case "weekday":   result += formatted("EEEE")
            case "timestamp": result += String(Int(now.timeIntervalSince1970))
            case "uuid":      result += uuid().uuidString
            case "clipboard": result += clipboard() ?? ""
            default:          result += whole                       // unknown → leave as written
            }
        }
        result += ns.substring(from: cursor)
        return result
    }
}
