import Foundation

/// Where one launcher's game keeps its saves and settings, inside a profile's game folder.
///
///     // The game writes everything in saves/: keep the whole folder.
///     SaveLayout(folder: "saves", settings: ["config.ini", "keybinds.ini"])
///     // Saves sit beside the ROM in rom/: only these files are saves, never the ROM.
///     SaveLayout(folder: "rom", settings: ["controls.ini"], files: .matching { $0.hasSuffix(".sav") || $0.hasSuffix(".state") })
public struct SaveLayout: Sendable {
    /// Which files in the save folder are the player's saves.
    public enum Files: Sendable {
        /// Everything in the folder except hidden files.
        case wholeFolder
        /// Only files whose lowercased name passes, the rest of the folder (a ROM, a cache) left alone.
        case matching(@Sendable (String) -> Bool)
    }

    /// The save folder, relative to the game folder: "saves", "rom", "user".
    public var folder: String
    /// The player's settings kept beside the saves when a profile is deleted, relative to the game folder.
    public var settings: [String]
    public var files: Files
    /// What a backup must hold to be put back, by the lowercased file names at its root. Default: anything.
    public var isBackup: @Sendable ([String]) -> Bool
    /// Left out when a profile is copied, by name at the profile's root: a build kept for Roll Back, a rebuild in
    /// progress, a cache.
    public var notCopied: Set<String>
    /// Folders made empty in a copy, relative to the profile, in place of ones left out (a cache).
    public var emptyInCopy: [String]
    /// Removed from a copy, relative to the profile, file or link: a temporary ROM must never be duplicated.
    public var removedFromCopy: [String]

    public init(folder: String = "saves", settings: [String] = [], files: Files = .wholeFolder,
                isBackup: @escaping @Sendable ([String]) -> Bool = { _ in true },
                notCopied: Set<String> = ["previous", "rebuild.partial"], emptyInCopy: [String] = [],
                removedFromCopy: [String] = []) {
        self.folder = folder
        self.settings = settings
        self.files = files
        self.isBackup = isBackup
        self.notCopied = notCopied
        self.emptyInCopy = emptyInCopy
        self.removedFromCopy = removedFromCopy
    }

    /// The save folder of a game folder.
    public func saves(game: URL) -> URL {
        game.appending(path: folder, directoryHint: .isDirectory)
    }

    /// Whether a file in the save folder is a save.
    public func isSave(_ name: String) -> Bool {
        guard !name.hasPrefix(".") else { return false }
        switch files {
        case .wholeFolder: return true
        case .matching(let test): return test(name.lowercased())
        }
    }

    /// The saves in a save folder, by name, sorted.
    func saveNames(in saves: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: saves.path)) ?? []).filter(isSave).sorted()
    }
}
