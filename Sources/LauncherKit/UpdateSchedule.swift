import Foundation

/// Throttling and offline JSON caching for upstream update checks.
public enum UpdateSchedule {
    /// Default check cadence: once a day.
    public static let defaultInterval: TimeInterval = 24 * 3600

    /// True when no check has run yet, the last check is older than `interval`, or the system clock moved backwards.
    public static func isDue(lastCheck: Date?, interval: TimeInterval = defaultInterval, now: Date = .now) -> Bool {
        guard let lastCheck else { return true }
        let age = now.timeIntervalSince(lastCheck)
        return age >= interval || age < 0
    }

    /// Reads a cached JSON payload written with `writeCache`.
    public static func readCache<T: Decodable>(_ type: T.Type, from file: URL) -> T? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(type, from: data)
    }

    /// Writes a Codable payload atomically with ISO-8601 dates, creating parent folders if needed.
    public static func writeCache<T: Encodable>(_ value: T, to file: URL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(value).write(to: file, options: .atomic)
    }
}
