import Foundation

/// A ROM unpacked for one run, or for one build: a private folder (mode 700) under `root`, a file only the player
/// can read, deleted when the game quits. Never a lasting copy.
///
/// Give `root` a dedicated folder (such as "<data>/RunROM"), never the data folder itself or a folder of the
/// player's: `removeLeftovers` deletes what it finds there named "rom-" and a UUID.
public struct TemporaryROM: Sendable, Equatable {
    /// The file to pass to the game.
    public var url: URL
    /// The private folder holding it, nil when the ROM is passed where it is.
    public var folder: URL?

    public init(url: URL, folder: URL?) {
        self.url = url
        self.folder = folder
    }

    /// A plain file on disk, passed where it is.
    public static func inPlace(_ url: URL) -> TemporaryROM {
        TemporaryROM(url: url, folder: nil)
    }

    /// Writes `bytes` as `name` in a new private folder under `root`. On failure nothing is left behind.
    public static func write(_ bytes: Data, name: String, root: URL) throws -> TemporaryROM {
        let fm = FileManager.default
        let folder = root.appending(path: "\(prefix)\(UUID().uuidString)", directoryHint: .isDirectory)
        do {
            try fm.createDirectory(at: root, withIntermediateDirectories: true)
            try fm.createDirectory(at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
            let file = folder.appending(path: Self.safeFilename(name))
            guard fm.createFile(atPath: file.path, contents: bytes, attributes: [.posixPermissions: 0o600]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            return TemporaryROM(url: file, folder: folder)
        } catch {
            try? fm.removeItem(at: folder)
            throw error
        }
    }

    /// Sanitizes a ROM filename to a single safe component, falling back to `"rom.bin"` for degenerate names.
    static func safeFilename(_ name: String) -> String {
        var component = (name as NSString).lastPathComponent
        let scalars = component.unicodeScalars.filter {
            !CharacterSet.controlCharacters.contains($0) && $0 != "/" && $0 != ":"
        }
        component = String(String.UnicodeScalarView(scalars)).trimmingCharacters(in: .whitespaces)
        component = String(component.drop(while: { $0 == "." }))
        return component.isEmpty ? "rom.bin" : component
    }

    /// Deletes the private copy. A ROM passed in place is left alone.
    public func discard() {
        if let folder { try? FileManager.default.removeItem(at: folder) }
    }

    static let prefix = "rom-"

    /// Removes private copies a crash or a forced quit left behind. Call it at launch. Only folders named exactly as
    /// `write` names them ("rom-" and a UUID) go; "rom-hacks" or a file stays.
    public static func removeLeftovers(in root: URL) {
        let fm = FileManager.default
        for folder in (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        where isLeftover(folder) {
            try? fm.removeItem(at: folder)
        }
    }

    /// A folder named "rom-" followed by a UUID: the name `write` gives.
    static func isLeftover(_ url: URL) -> Bool {
        let name = url.lastPathComponent
        guard name.hasPrefix(prefix), UUID(uuidString: String(name.dropFirst(prefix.count))) != nil else { return false }
        return (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
    }
}
