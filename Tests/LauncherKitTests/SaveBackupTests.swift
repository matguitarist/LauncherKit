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
        try await backup.restore(zip, into: saves)
        #expect(read(saves.appending(path: "save.srm")) == "save")
        // The ROM stayed where it was, and never went into the zip.
        #expect(read(saves.appending(path: "game.sfc")) == "rom")
        let listing = try await zipListing(zip)
        #expect(listing == ["save.srm"])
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
