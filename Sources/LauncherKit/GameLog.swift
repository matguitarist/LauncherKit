import Foundation
import LogKit

/// Reads a recomp's own output for LogKit's viewer: "[host +0.083s] renderer initialized", "[mods] intro skip: 1/1
/// hooks", "[Launcher] ROM unreadable: …", or a plain line. Every line is an entry; one without a time takes the last
/// time seen, so the columns line up.
///
///     GameLogSheet(log: url, profileName: name, parser: GameLog.Parser())
public enum GameLog {
    /// Words that make a line an error, compared in lowercase.
    public static let errorWords = ["error", "failed", "fatal", "crash", "unreadable", "cannot ", "can't "]
    /// Words that make a line a warning.
    public static let warningWords = ["warning", "warn:"]

    /// One line: its source ("host"), its time ("+812.410s" → "00:13:32") when the tag has one, its level and
    /// message. nil for a blank line. A time that isn't finite, below 0 or from 1e9 seconds is left out.
    public static func parseLine(_ line: Substring, errorWords: [String] = errorWords,
                                 warningWords: [String] = warningWords) -> ParsedLine? {
        let text = line.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        var source = ""
        var time: String?
        var message = Substring(text)
        if text.first == "[", let close = text.firstIndex(of: "]") {
            let tag = text[text.index(after: text.startIndex)..<close]
            let parts = tag.split(separator: " ", maxSplits: 1)
            source = String(parts.first ?? "")
            if parts.count == 2 {
                let rest = parts[1].drop(while: { $0 == " " })
                if rest.hasPrefix("+"), rest.hasSuffix("s"), let seconds = Double(rest.dropFirst().dropLast()),
                   seconds.isFinite, seconds >= 0, seconds < 1e9 {
                    time = elapsed(seconds)
                } else if !rest.isEmpty {
                    source = String(tag)
                }
            }
            message = text[text.index(after: close)...].drop { $0 == " " }
        }
        return ParsedLine(time: time, level: level(of: message, errorWords: errorWords, warningWords: warningWords),
                          source: source, message: String(message))
    }

    /// 812.41 → "00:13:32": one width for every line. `seconds` must be finite, 0 or more and under 1e9
    /// (`parseLine` leaves out any other): `Int(_:)` traps on the rest, so anything else reads "00:00:00".
    public static func elapsed(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0, seconds < 1e9 else { return "00:00:00" }
        let whole = Int(seconds)
        return String(format: "%02d:%02d:%02d", whole / 3600, whole / 60 % 60, whole % 60)
    }

    public static func level(of message: Substring, errorWords: [String] = errorWords,
                             warningWords: [String] = warningWords) -> LogLevel {
        let lower = message.lowercased()
        if errorWords.contains(where: lower.contains) { return .error }
        if warningWords.contains(where: lower.contains) { return .warning }
        return .info
    }

    /// The game's log as entries, every one with a time: lines without one take the last time seen (00:00:00
    /// before the first). A game whose log has other error words passes its own.
    public struct Parser: LogParser, Sendable {
        public var errorWords: [String]
        public var warningWords: [String]

        public init(errorWords: [String] = GameLog.errorWords, warningWords: [String] = GameLog.warningWords) {
            self.errorWords = errorWords
            self.warningWords = warningWords
        }

        public func parse(_ text: String) -> LogDocument {
            var entries: [LogEntry] = []
            var last = GameLog.elapsed(0)
            LogLines.forEach(in: text) { line in
                guard let parsed = GameLog.parseLine(line, errorWords: errorWords, warningWords: warningWords) else { return }
                let time = parsed.time ?? last
                last = time
                entries.append(LogEntry(id: entries.count, time: time, level: parsed.level, source: parsed.source, message: parsed.message))
            }
            return LogDocument(entries: entries)
        }
    }
}
