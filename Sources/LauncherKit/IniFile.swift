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

    public var text: String { lines.isEmpty ? "" : lines.joined(separator: newline) + newline }

    /// Unique section names in order of first appearance (deduplicated without case).
    public var sections: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for line in lines {
            guard let name = Self.sectionName(from: line) else { continue }
            if seen.insert(name.lowercased()).inserted {
                result.append(name)
            }
        }
        return result
    }

    /// The value of the last line with this key in the section (across duplicate `[Section]` blocks if any):
    /// the game reads every line in turn, so the last one wins.
    public func value(_ key: String, in section: String) -> String? {
        var found: String?
        for range in ranges(of: section) {
            for line in lines[range] {
                if let (k, v) = Self.split(line), k.caseInsensitiveCompare(key) == .orderedSame { found = v }
            }
        }
        return found
    }

    /// Sets every line with this key in the section (across duplicate `[Section]` blocks too, since a later
    /// duplicate would otherwise win), or adds one after the section's last key.
    public mutating func set(_ key: String, to value: String, in section: String) {
        let padded = key.count < keyWidth ? key.padding(toLength: keyWidth, withPad: " ", startingAt: 0) : key
        let line = "\(padded)\(separator)\(value)"
        let matchingRanges = ranges(of: section)
        guard let lastRange = matchingRanges.last else {
            if !lines.isEmpty { lines.append("") }
            lines.append("[\(section)]")
            lines.append(line)
            return
        }
        var replaced = false
        for range in matchingRanges {
            for index in range {
                if let (k, _) = Self.split(lines[index]), k.caseInsensitiveCompare(key) == .orderedSame {
                    lines[index] = line
                    replaced = true
                }
            }
        }
        guard !replaced else { return }
        // Add after the section's last key, before any blank lines that separate it from the next one.
        var insertAt = lastRange.upperBound
        while insertAt > lastRange.lowerBound, lines[insertAt - 1].trimmingCharacters(in: .whitespaces).isEmpty { insertAt -= 1 }
        lines.insert(line, at: insertAt)
    }

    /// Removes every line with this key in `section` (across duplicate `[Section]` blocks too), keeping comments,
    /// blank lines, and other keys intact.
    public mutating func remove(_ key: String, in section: String) {
        var toRemove = IndexSet()
        for range in ranges(of: section) {
            for index in range {
                if let (k, _) = Self.split(lines[index]), k.caseInsensitiveCompare(key) == .orderedSame {
                    toRemove.insert(index)
                }
            }
        }
        for index in toRemove.sorted(by: >) {
            lines.remove(at: index)
        }
    }

    /// Every range of lines after a matching "[section]" up to the next section header.
    private func ranges(of section: String) -> [Range<Int>] {
        var result: [Range<Int>] = []
        var index = 0
        while index < lines.count {
            if let name = Self.sectionName(from: lines[index]),
               name.caseInsensitiveCompare(section) == .orderedSame {
                let start = index + 1
                var end = start
                while end < lines.count, Self.sectionName(from: lines[end]) == nil { end += 1 }
                result.append(start..<end)
                index = end
            } else {
                index += 1
            }
        }
        return result
    }

    private static func sectionName(from line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("["), let close = trimmed.firstIndex(of: "]") else { return nil }
        let after = trimmed[trimmed.index(after: close)...].trimmingCharacters(in: .whitespaces)
        guard after.isEmpty || after.hasPrefix(";") || after.hasPrefix("#") else { return nil }
        let name = trimmed[trimmed.index(after: trimmed.startIndex)..<close].trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? nil : name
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
    /// Every key and value in a section, in file order (across duplicate `[Section]` blocks if any).
    public func entries(in section: String) -> [(key: String, value: String)] {
        var result: [(key: String, value: String)] = []
        for range in ranges(of: section) {
            for line in lines[range] {
                if let entry = Self.split(line) { result.append(entry) }
            }
        }
        return result
    }

    /// The file at `url`, or an empty one when it doesn't exist yet.
    public static func read(_ url: URL, keyWidth: Int = 0, fallback: String = "") -> IniFile {
        IniFile(text: (try? fileText(at: url)) ?? fallback, keyWidth: keyWidth)
    }

    /// The file at `url` with the separator the launcher writes, as sm-video.ini's "Key=value".
    public static func read(_ url: URL, separator: String, keyWidth: Int = 0, fallback: String = "") -> IniFile {
        IniFile(text: (try? fileText(at: url)) ?? fallback, separator: separator, keyWidth: keyWidth)
    }

    /// Reads the file at `url`, returning an empty `IniFile` (or `fallback`) only when the file does not exist
    /// (`ENOENT`). Permission, I/O, or other read errors are propagated so callers don't overwrite an unreadable file.
    public static func contents(of url: URL, separator: String = " = ", keyWidth: Int = 0, fallback: String = "") throws -> IniFile {
        IniFile(text: try fileText(at: url) ?? fallback, separator: separator, keyWidth: keyWidth)
    }

    /// The file's text (UTF-8, or Latin-1 fallback), returning `nil` only for `ENOENT` and throwing all other errors.
    private static func fileText(at url: URL) throws -> String? {
        do {
            let data = try Data(contentsOf: url)
            return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        } catch let error as NSError where isNoSuchFile(error) {
            return nil
        }
    }

    private static func isNoSuchFile(_ error: NSError) -> Bool {
        if error.domain == NSPOSIXErrorDomain && error.code == Int(ENOENT) { return true }
        if error.domain == NSCocoaErrorDomain && error.code == CocoaError.fileReadNoSuchFile.rawValue { return true }
        return error.underlyingErrors.contains { isNoSuchFile($0 as NSError) }
    }

    /// Writes the file only when its text changed, so an untouched file keeps its date.
    public func write(to url: URL, unlessSameAs before: String?) throws {
        guard text != before || !FileManager.default.fileExists(atPath: url.path) else { return }
        try text.write(to: url, atomically: true, encoding: .utf8)
    }
}
