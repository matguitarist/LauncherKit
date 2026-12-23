import Foundation

/// Rules for profile names. The words the player sees ("Copy", the default name) come from the app, which has the
/// translations.
public enum ProfileName {
    /// Trims spaces and line breaks, collapses inner runs of spaces, and strips leading dots (`"."`, `".."`,
    /// `".hidden"`): an empty result becomes `fallback`.
    public static func clean(_ text: String, fallback: String) -> String {
        let words = text.split(whereSeparator: \.isWhitespace)
        let joined = words.joined(separator: " ")
        let trimmed = String(joined.drop(while: { $0 == "." || $0.isWhitespace }))
        return trimmed.isEmpty ? fallback : trimmed
    }

    /// "Super Metroid Copy", then "… Copy 2", "… Copy 3" when those are taken.
    public static func copy(of name: String, existing: [String], suffix: String) -> String {
        let taken = Set(existing)
        let first = "\(name) \(suffix)"
        if !taken.contains(first) { return first }
        var number = 2
        while taken.contains("\(first) \(number)") { number += 1 }
        return "\(first) \(number)"
    }

    /// "Super Metroid – 2026-11-22 14-05", safe as a file name: slashes and colons become dashes, control
    /// characters and leading dots are stripped so hidden or parent names are never generated.
    public static func dated(_ name: String, date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let stamp = String(format: "%04d-%02d-%02d %02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0)
        let replaced = name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        let scalars = replaced.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }
        var safe = String(String.UnicodeScalarView(scalars)).trimmingCharacters(in: .whitespaces)
        safe = String(safe.drop(while: { $0 == "." || $0.isWhitespace }))
        if safe.isEmpty { safe = "Profile" }
        return "\(safe) – \(stamp)"
    }
}
