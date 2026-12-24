import Foundation

enum L10n {
    static let language = Bundle.main.preferredLocalizations.first ?? "zh-Hans"
    private static let locale = Locale(identifier: language)
    static let rtl = Locale.Language(identifier: language).characterDirection == .rightToLeft

    // A Chinese default also keeps the Swift package usable without app resources.
    static func text(_ key: String, _ fallback: String, _ values: Any...) -> String {
        let format = Bundle.main.localizedString(forKey: key, value: fallback, table: nil)
        guard !values.isEmpty else { return format }
        let arguments = values.map { value in
            let text = String(describing: value)
            return rtl ? "\u{2068}" + text + "\u{2069}" : text
        }
        return String(format: format, locale: locale, arguments: arguments)
    }

    static func count(_ key: String, _ fallback: String, _ count: Int) -> String {
        let format = Bundle.main.localizedString(forKey: key, value: fallback, table: nil)
        return String(format: format, locale: locale, arguments: [Int64(count)])
    }

    static func version(_ string: String) -> String {
        rtl ? "\u{2066}" + string + "\u{2069}" : string
    }

    static func transition(_ from: String, _ to: String) -> String {
        version(from + " → " + to)
    }

    static func relativeTime(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.dateTimeStyle = .named
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    static func releaseDate(_ string: String) -> String {
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        for format in ["yyyy-MM-dd", "EEE, dd MMM yyyy HH:mm:ss Z", "EEE, d MMM yyyy HH:mm:ss Z"] {
            parser.dateFormat = format
            let value = format == "yyyy-MM-dd" ? String(string.prefix(10)) : string
            if let date = parser.date(from: value) {
                return date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale))
            }
        }
        return string
    }
}
