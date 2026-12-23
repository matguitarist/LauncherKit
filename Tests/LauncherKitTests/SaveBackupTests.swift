@testable import LauncherKit
import Foundation
import Testing

struct SaveBackupTests {
    let srm = SaveLayout(files: .matching { $0.hasSuffix(".srm") || $0.hasSuffix(".srm.bak") })

    @Test func backsUpAndRestoresTheWholeFolder() async throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let saves = root.appending(path: "saves"), backups = root.appending(path: "backups")
        try put("one", at: saves.appending(path: "save1"))
        try put("ini", at: saves.appending(path: "config.ini"))
        let backup = SaveBackup(SaveLayout())
        let zip = try await backup.backup(saves: saves, into: backups, profileName: "AM2R", date: Date(timeIntervalSince1970: 0))
        #expect(zip.lastPathComponent.hasPrefix("AM2R – "))
        #expect(backup.list(in: backups).count == 1)
        try put("two", at: saves.appending(path: "save1"))
        try put("new", at: saves.appending(path: "save2"))
        try await backup.restore(zip, into: saves)
        #expect(read(saves.appending(path: "save1")) == "one")
        #expect(names(saves) == ["config.ini", "save1"])
    }

    @Test func aLabelGoesInParentheses() {
        let name = SaveBackup.name(profileName: "SM", label: "before restore", date: Date(timeIntervalSince1970: 0))
        #expect(name.hasPrefix("SM – ") && name.hasSuffix(" (before restore)"))
        let sanitized = SaveBackup.name(profileName: "SM", label: "before 1.0/2.0:test\n", date: Date(timeIntervalSince1970: 0))
        #expect(!sanitized.contains("/") && !sanitized.contains(":") && !sanitized.contains("\n"))
        let onlyBad = SaveBackup.name(profileName: "SM", label: "/:\n", date: Date(timeIntervalSince1970: 0))
        #expect(!onlyBad.contains("(") && !onlyBad.contains(")"))
    }

    @Test func onlyMatchingSavesGoInAndComeBack() async throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let saves = root.appending(path: "rom"), backups = root.appending(path: "backups")
        try put("save", at: saves.appending(path: "save.srm"))
        try put("rom", at: saves.appending(path: "game.sfc"))
        let backup = SaveBackup(srm)
        let zip = try await backup.backup(saves: saves, into: backups, profileName: "SM")
        try put("later", at: saves.appending(path: "save.srm"))
        // An extra matching save created after the backup must be removed when restoring.
        try put("extra", at: saves.appending(path: "extra.srm"))
        try await backup.restore(zip, into: saves)
        #expect(read(saves.appending(path: "save.srm")) == "save")
        #expect(!FileManager.default.fileExists(atPath: saves.appending(path: "extra.srm").path))
        // The ROM stayed where it was, and never went into the zip.
        #expect(read(saves.appending(path: "game.sfc")) == "rom")
        let listing = try await zipListing(zip)
        #expect(listing == ["save.srm"])
    }

    @Test func pruneKeepsNewestBackups() async throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let saves = root.appending(path: "saves"), backups = root.appending(path: "backups")
        try put("1", at: saves.appending(path: "save1"))
        let backup = SaveBackup(SaveLayout())
        for i in 0..<4 {
            _ = try await backup.backup(saves: saves, into: backups, profileName: "SM",
                                        date: Date(timeIntervalSince1970: TimeInterval(1_700_000_000 + i * 60)))
        }
        #expect(backup.list(in: backups).count == 4)
        let removed = try backup.prune(keeping: 2, in: backups)
        #expect(removed.count == 2)
        #expect(backup.list(in: backups).count == 2)
    }

    @Test func nothingToBackUpIsNoSaves() async throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        try put("rom", at: root.appending(path: "saves/game.sfc"))
        await #expect(throws: SaveBackup.Failure.noSaves) {
            try await SaveBackup(srm).backup(saves: root.appending(path: "saves"), into: root.appending(path: "b"), profileName: "SM")
        }
    }

    @Test func aZipWithoutSavesIsNotABackup() async throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let other = root.appending(path: "other"), backups = root.appending(path: "backups")
        try put("x", at: other.appending(path: "readme.txt"))
        let zip = try await SaveBackup(SaveLayout()).backup(saves: other, into: backups, profileName: "X")
        await #expect(throws: SaveBackup.Failure.notABackup) {
            try await SaveBackup(srm).restore(zip, into: root.appending(path: "saves"))
        }
        let picky = SaveLayout(isBackup: { $0.contains("config.ini") })
        await #expect(throws: SaveBackup.Failure.notABackup) {
            try await SaveBackup(picky).restore(zip, into: root.appending(path: "saves"))
        }
    }

    @Test func aRestoreThatFailsChangesNoSave() async throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let saves = root.appending(path: "rom"), backups = root.appending(path: "backups")
        try put("a then", at: saves.appending(path: "a.srm"))
        try put("b then", at: saves.appending(path: "b.srm"))
        let backup = SaveBackup(srm)
        let zip = try await backup.backup(saves: saves, into: backups, profileName: "SM")
        // b.srm comes out of the zip unreadable, so copying it fails after a.srm went in.
        try unreadable(entry: "b.srm", in: zip)
        try put("a now", at: saves.appending(path: "a.srm"))
        try put("b now", at: saves.appending(path: "b.srm"))
        await #expect(throws: SaveBackup.Failure.self) { try await backup.restore(zip, into: saves) }
        #expect(read(saves.appending(path: "a.srm")) == "a now")
        #expect(read(saves.appending(path: "b.srm")) == "b now")
        #expect(names(saves) == ["a.srm", "b.srm"])
        // No hidden copy left behind either.
        #expect(try FileManager.default.contentsOfDirectory(atPath: saves.path).sorted() == ["a.srm", "b.srm"])
    }

    /// Makes an entry unreadable (mode 200) in the zip's central directory.
    func unreadable(entry: String, in zip: URL) throws {
        var data = try Data(contentsOf: zip)
        let signature = Data([0x50, 0x4B, 0x01, 0x02])
        var start = data.startIndex
        var patched = false
        while let found = data.range(of: signature, in: start..<data.endIndex) {
            let at = found.lowerBound
            let nameLength = Int(data[at + 28]) | Int(data[at + 29]) << 8
            let name = String(decoding: data[(at + 46)..<(at + 46 + nameLength)], as: UTF8.self)
            if name == entry {
                // External attributes at 38: the Unix mode in the high 16 bits, a regular file the owner can only
                // write (ditto reads a mode of 0 as none given).
                let mode: UInt32 = 0o100200 << 16
                for i in 0..<4 { data[at + 38 + i] = UInt8((mode >> (8 * UInt32(i))) & 0xFF) }
                patched = true
            }
            start = found.upperBound
        }
        #expect(patched)
        try data.write(to: zip)
    }

    func zipListing(_ zip: URL) async throws -> [String] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/zipinfo")
        process.arguments = ["-1", zip.path]
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init).sorted()
    }
}
