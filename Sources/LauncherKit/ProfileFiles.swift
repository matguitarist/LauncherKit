import Foundation

/// Copying a profile, and keeping its saves when it's deleted.
public struct ProfileFiles: Sendable {
    public var layout: SaveLayout

    public init(_ layout: SaveLayout) {
        self.layout = layout
    }

    /// Copies `profile` to `copy` (which must not exist): the game with its saves and settings, without what the
    /// layout leaves out. Symbolic links stay links. On failure nothing is left at `copy`.
    public func duplicate(_ profile: URL, to copy: URL) throws {
        let fm = FileManager.default
        // Never into a folder that's there: the cleanup below would delete it.
        guard (try? fm.attributesOfItem(atPath: copy.path)) == nil else {
            throw CocoaError(.fileWriteFileExists, userInfo: [NSFilePathErrorKey: copy.path])
        }
        do {
            try fm.createDirectory(at: copy, withIntermediateDirectories: true)
            for item in try fm.contentsOfDirectory(at: profile, includingPropertiesForKeys: nil)
            where !layout.notCopied.contains(item.lastPathComponent) {
                try fm.copyItem(at: item, to: copy.appending(path: item.lastPathComponent))
            }
            for path in layout.removedFromCopy {
                let item = copy.appending(path: path)
                // A link to a file that's gone still counts: fileExists follows links.
                if (try? fm.attributesOfItem(atPath: item.path)) != nil { try fm.removeItem(at: item) }
            }
            for path in layout.emptyInCopy {
                try fm.createDirectory(at: copy.appending(path: path, directoryHint: .isDirectory), withIntermediateDirectories: true)
            }
        } catch {
            try? fm.removeItem(at: copy)
            throw error
        }
    }

    /// True when the game folder holds a save.
    public func hasSaves(game: URL) -> Bool {
        !layout.saveNames(in: layout.saves(game: game)).isEmpty
    }

    /// Moves the game's saves into `kept` (`kept/<folder>/`) and copies the settings beside them. On failure
    /// `kept` is removed and the saves are where they were.
    public func keepSaves(game: URL, in kept: URL) throws {
        let fm = FileManager.default
        let saves = layout.saves(game: game)
        let keptSaves = kept.appending(path: layout.folder, directoryHint: .isDirectory)
        try fm.createDirectory(at: kept, withIntermediateDirectories: true)
        var moved: [String] = []
        do {
            for path in layout.settings where fm.fileExists(atPath: game.appending(path: path).path) {
                let target = kept.appending(path: path)
                try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fm.copyItem(at: game.appending(path: path), to: target)
            }
            switch layout.files {
            case .wholeFolder:
                if fm.fileExists(atPath: saves.path) {
                    try fm.createDirectory(at: keptSaves.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try fm.moveItem(at: saves, to: keptSaves)
                }
            case .matching:
                try fm.createDirectory(at: keptSaves, withIntermediateDirectories: true)
                for name in layout.saveNames(in: saves) {
                    try fm.moveItem(at: saves.appending(path: name), to: keptSaves.appending(path: name))
                    moved.append(name)
                }
            }
        } catch {
            // Put back the files already moved, then drop the half-kept folder.
            for name in moved { try? fm.moveItem(at: keptSaves.appending(path: name), to: saves.appending(path: name)) }
            if case .wholeFolder = layout.files, !fm.fileExists(atPath: saves.path), fm.fileExists(atPath: keptSaves.path) {
                try? fm.moveItem(at: keptSaves, to: saves)
            }
            try? fm.removeItem(at: kept)
            throw error
        }
    }
}
