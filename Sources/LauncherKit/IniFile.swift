import Foundation

/// Reads and edits a game's .ini file ([Section] then Key = value), changing only the keys asked for and keeping
/// every other line, comment, blank line and line ending as it was. `key = value` or `key=value` (the separator the
/// launcher writes), no quotes, and `#` or `;` comment lines, which may themselves hold an "=". Sections and keys
/// are found without case.
///
///     var config = IniFile.read(game.appending(path: "config.ini"))
///     config.set("Fullscreen", to: "1", in: "Graphics")
///     try config.write(to: url, unlessSameAs: before)
public struct IniFile: Equatable, Sendable {
    public private(set) var lines: [String]
    /// What sits between a key and its value in lines the launcher writes.
    private let separator: String
    /// Kept from the file, so an edit doesn't rewrite every line ending.
    private let newline: String
    /// Keys the launcher writes are padded to this width, as keybinds.ini lines up "a       = X".
    private let keyWidth: Int

    public init(text: String, separator: String = " = ", keyWidth: Int = 0) {
        self.separator = separator
        self.keyWidth = keyWidth
        // Windows editors start a file with a byte order mark, which would hide "[General]" on the first line.
        let text = text.unicodeScalars.first == "\u{FEFF}" ? String(String.UnicodeScalarView(text.unicodeScalars.dropFirst())) : text
        newline = text.contains("\r\n") ? "\r\n" : "\n"
        lines = text.isEmpty ? [] : text.components(separatedBy: "\n").map {
            // "\r\n" is one Character in Swift, so trim the code unit, not the Character.
            $0.utf16.last == 13 ? String($0.utf16.dropLast())! : $0
        }
        while lines.last == "" { lines.removeLast() }
    }

    public var text: String { lines.joined(separator: newline) + newline }

    /// The value of the last line with this key in the section: the game reads every line in turn, so the last one wins.
    public func value(_ key: String, in section: String) -> String? {
        guard let range = range(of: section) else { return nil }
        var found: String?
        for line in lines[range] {
            if let (k, v) = Self.split(line), k.caseInsensitiveCompare(key) == .orderedSame { found = v }
        }
        return found
    }

    /// Sets every line with this key in the section (a later duplicate would otherwise win),
    /// or adds one after the section's last key.
    public mutating func set(_ key: String, to value: String, in section: String) {
        let padded = key.count < keyWidth ? key.padding(toLength: keyWidth, withPad: " ", startingAt: 0) : key
        let line = "\(padded)\(separator)\(value)"
        guard let range = range(of: section) else {
            if !lines.isEmpty { lines.append("") }
            lines.append("[\(section)]")
            lines.append(line)
            return
        }
        var replaced = false
        for index in range {
            if let (k, _) = Self.split(lines[index]), k.caseInsensitiveCompare(key) == .orderedSame {
                lines[index] = line
                replaced = true
            }
        }
        guard !replaced else { return }
        // Add after the section's last key, before any blank lines that separate it from the next one.
        var insertAt = range.upperBound
        while insertAt > range.lowerBound, lines[insertAt - 1].trimmingCharacters(in: .whitespaces).isEmpty { insertAt -= 1 }
        lines.insert(line, at: insertAt)
    }

    /// The lines after "[section]" up to the next section header.
    private func range(of section: String) -> Range<Int>? {
        guard let header = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).caseInsensitiveCompare("[\(section)]") == .orderedSame }) else { return nil }
        var end = header + 1
        while end < lines.count, !lines[end].trimmingCharacters(in: .whitespaces).hasPrefix("[") { end += 1 }
        return (header + 1)..<end
    }

    private static func split(_ line: String) -> (String, String)? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.hasPrefix("#"), !trimmed.hasPrefix(";"), let eq = trimmed.firstIndex(of: "=") else { return nil }
        let key = trimmed[..<eq].trimmingCharacters(in: .whitespaces)
        let value = trimmed[trimmed.index(after: eq)...].trimmingCharacters(in: .whitespaces)
        return key.isEmpty ? nil : (key, value)
    }
}

extension IniFile {
    /// Every key and value in a section, in file order.
    public func entries(in section: String) -> [(key: String, value: String)] {
        var inside = false
        var result: [(key: String, value: String)] = []
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("[") {
                inside = trimmed.caseInsensitiveCompare("[\(section)]") == .orderedSame
                continue
            }
            guard inside, !trimmed.hasPrefix("#"), !trimmed.hasPrefix(";"), let eq = trimmed.firstIndex(of: "=") else { continue }
            let key = trimmed[..<eq].trimmingCharacters(in: .whitespaces)
            if !key.isEmpty { result.append((key, trimmed[trimmed.index(after: eq)...].trimmingCharacters(in: .whitespaces))) }
        }
        return result
    }

    /// The file at `url`, or an empty one when it doesn't exist yet.
    public static func read(_ url: URL, keyWidth: Int = 0, fallback: String = "") -> IniFile {
        IniFile(text: contents(of: url) ?? fallback, keyWidth: keyWidth)
    }

    /// The file at `url` with the separator the launcher writes, as sm-video.ini's "Key=value".
    public static func read(_ url: URL, separator: String, keyWidth: Int = 0, fallback: String = "") -> IniFile {
        IniFile(text: contents(of: url) ?? fallback, separator: separator, keyWidth: keyWidth)
    }

    /// The file's text: UTF-8, or Latin-1, which reads any bytes, so a stray accent never makes a file look empty.
    private static func contents(of url: URL) -> String? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
    }

    /// Writes the file only when its text changed, so an untouched file keeps its date.
    public func write(to url: URL, unlessSameAs before: String?) throws {
        guard text != before || !FileManager.default.fileExists(atPath: url.path) else { return }
        try text.write(to: url, atomically: true, encoding: .utf8)
    }
}
