import ArchiveKit
import Foundation

/// Zipped copies of a profile's saves, and putting one back, through ArchiveKit's `BackupFolder`. A backup is a
/// plain zip with the save files at its root, named "<profile> – 2026-11-22 14-05.zip", or with a label,
/// "<profile> – 2026-11-22 14-05 (before restore).zip". Only saves go in: never a ROM beside them.
public struct SaveBackup: Sendable {
    public typealias Backup = BackupFolder.Backup

    /// The app turns each into a sentence.
    public enum Failure: Error, Equatable, Sendable {
        case noSaves
        case notABackup
        case failed(String)
    }

    public var layout: SaveLayout

    public init(_ layout: SaveLayout) {
        self.layout = layout
    }

    /// ArchiveKit's view of one profile's backups folder. With `.delete`, a pruned or deleted backup, and the save
    /// folder a `.wholeFolder` restore replaces, are deleted rather than moved to the Trash: the app backs the saves
    /// up first ("before restore").
    func folder(_ url: URL) -> BackupFolder {
        BackupFolder(root: url, disposal: .delete)
    }

    /// The backup's name without ".zip".
    public static func name(profileName: String, label: String?, date: Date) -> String {
        let base = ProfileName.dated(profileName, date: date)
        return label.map { "\(base) (\($0))" } ?? base
    }

    /// Zips the saves in `saves` into `folder`. `label` is added to the name, e.g. "before restore".
    @discardableResult
    public func backup(saves: URL, into folder: URL, profileName: String, label: String? = nil,
                       date: Date = .now) async throws(Failure) -> URL {
        let fm = FileManager.default
        let names = layout.saveNames(in: saves)
        guard !names.isEmpty else { throw .noSaves }
        let name = Self.name(profileName: profileName, label: label, date: date)
        // Only the saves are staged, so nothing else in the folder (a ROM, a link) can enter a backup.
        let staging = fm.temporaryDirectory.appending(path: "SaveBackup-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: staging) }
        do {
            try fm.createDirectory(at: staging, withIntermediateDirectories: true)
            for name in names {
                try fm.copyItem(at: saves.appending(path: name), to: staging.appending(path: name))
            }
            // Without keepParent the files sit at the root of the zip; a plain zip, without macOS metadata.
            return try await self.folder(folder).backUp(from: staging, name: name, date: date, macMetadata: false).url
        } catch ArchiveError.nothingToBackUp {
            throw .noSaves
        } catch {
            throw .failed("\(error)")
        }
    }

    /// The backups in `folder`, newest first.
    public func list(in folder: URL) -> [Backup] {
        self.folder(folder).list()
    }

    /// Puts the backup's saves into `saves`. The zip is unpacked beside it first and used only when complete; a
    /// zip holding one folder (a zipped save folder) works too. With `.wholeFolder` the folder is replaced; with
    /// `.matching` only the saves in it are, and the rest of the folder stays.
    public func restore(_ zip: URL, into saves: URL) async throws(Failure) {
        let backups = folder(zip.deletingLastPathComponent())
        guard let backup = try? backups.backup(at: zip) else { throw .notABackup }
        let layout = layout
        let accept: @Sendable (URL) -> Bool = { folder in
            let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).map { $0.lowercased() }
            return layout.isBackup(names) && names.contains(where: layout.isSave)
        }
        do {
            switch layout.files {
            case .wholeFolder:
                try await backups.restore(backup, into: saves, accept: accept)
            case .matching:
                let fm = FileManager.default
                let staging = fm.temporaryDirectory.appending(path: "SaveRestore-\(UUID().uuidString)", directoryHint: .isDirectory)
                defer { try? fm.removeItem(at: staging) }
                try await backups.restore(backup, into: staging, accept: accept)
                try fm.createDirectory(at: saves, withIntermediateDirectories: true)
                try Self.replace(layout.saveNames(in: staging), in: saves, from: staging)
            }
        } catch ArchiveError.notABackup, ArchiveError.unsafeEntry {
            throw .notABackup
        } catch {
            throw .failed("\(error)")
        }
    }

    /// Puts `names` from `source` into `saves`, all or none. Each is copied beside its target under a hidden
    /// name first, so a copy that fails changes no save; then each replaces its target, the one it replaced kept
    /// until all are in, so a failure there puts every save back.
    static func replace(_ names: [String], in saves: URL, from source: URL) throws {
        let fm = FileManager.default
        let tag = UUID().uuidString
        var copies: [(name: String, copy: URL)] = []
        var done: [(target: URL, replaced: URL?)] = []
        do {
            for name in names {
                let copy = saves.appending(path: ".\(name).restoring-\(tag)")
                try fm.copyItem(at: source.appending(path: name), to: copy)
                copies.append((name, copy))
            }
            for (name, copy) in copies {
                let target = saves.appending(path: name)
                if (try? fm.attributesOfItem(atPath: target.path)) != nil {
                    let replacedName = ".\(name).replaced-\(tag)"
                    _ = try fm.replaceItemAt(target, withItemAt: copy, backupItemName: replacedName,
                                             options: .withoutDeletingBackupItem)
                    done.append((target, saves.appending(path: replacedName)))
                } else {
                    try fm.moveItem(at: copy, to: target)
                    done.append((target, nil))
                }
            }
        } catch {
            for (target, replaced) in done.reversed() {
                if let replaced {
                    _ = try? fm.replaceItemAt(target, withItemAt: replaced)
                } else {
                    try? fm.removeItem(at: target)
                }
            }
            for (_, copy) in copies { try? fm.removeItem(at: copy) }
            throw error
        }
        for case (_, let replaced?) in done { try? fm.removeItem(at: replaced) }
    }
}
