import Foundation

/// Kobo stores timestamps as strings in a handful of formats depending on
/// firmware version. Parse leniently; format consistently.
enum KoboDate {

    private static let formatters: [DateFormatter] = {
        let patterns = [
            "yyyy-MM-dd'T'HH:mm:ss.SSS",
            "yyyy-MM-dd'T'HH:mm:ssZZZZZ",
            "yyyy-MM-dd'T'HH:mm:ss",
            "yyyy-MM-dd HH:mm:ss",
        ]
        return patterns.map { pattern in
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = TimeZone(secondsFromGMT: 0)
            f.dateFormat = pattern
            return f
        }
    }()

    private static let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let iso8601NoFraction = ISO8601DateFormatter()

    static func parse(_ string: String?) -> Date? {
        guard let string, !string.isEmpty else { return nil }
        if let d = iso8601.date(from: string) { return d }
        if let d = iso8601NoFraction.date(from: string) { return d }
        for formatter in formatters {
            if let d = formatter.date(from: string) { return d }
        }
        return nil
    }

    /// Stable storage format for the app's own database.
    static func storageString(from date: Date) -> String {
        iso8601NoFraction.string(from: date)
    }

    static func parseStorage(_ string: String?) -> Date? {
        parse(string)
    }
}

enum KoboVolumeID {
    /// Derives a human-readable title from a Kobo VolumeID such as
    /// `file:///mnt/onboard/Author%20Name%20-%20Some%20Book.epub` — the
    /// fallback for sideloaded books that have no `content` row.
    static func fallbackTitle(from volumeId: String) -> String {
        var name = volumeId
        if let url = URL(string: volumeId), url.scheme != nil {
            name = url.deletingPathExtension().lastPathComponent
        } else if let slash = name.lastIndex(of: "/") {
            name = String(name[name.index(after: slash)...])
            if let dot = name.lastIndex(of: ".") { name = String(name[..<dot]) }
        }
        name = name.removingPercentEncoding ?? name
        name = name.replacingOccurrences(of: "_", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Untitled" : name
    }
}
