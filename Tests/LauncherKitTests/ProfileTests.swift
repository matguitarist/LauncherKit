@testable import LauncherKit
import Foundation
import Testing

struct ProfileNameTests {
    @Test func cleansSpacesAndFallsBack() {
        #expect(ProfileName.clean("  Super   Metroid \n", fallback: "Game") == "Super Metroid")
        #expect(ProfileName.clean("   ", fallback: "Game") == "Game")
    }

    @Test func copiesTakeTheNextNumber() {
        #expect(ProfileName.copy(of: "A", existing: ["A"], suffix: "Copy") == "A Copy")
        #expect(ProfileName.copy(of: "A", existing: ["A", "A Copy", "A Copy 2"], suffix: "Copy") == "A Copy 3")
    }

    @Test func datedIsSafeAsAFileName() {
        let date = Date(timeIntervalSince1970: 1_764_000_000)
        let utc = TimeZone(identifier: "UTC")!
        #expect(ProfileName.dated("Fusion: 1/2", date: date, timeZone: utc) == "Fusion- 1-2 – 2025-11-24 16-00")
    }
}

struct ProfileFilesTests {
    @Test func aCopyLeavesOutWhatTheLayoutSays() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let profile = root.appending(path: "one"), copy = root.appending(path: "two")
        try put("save", at: profile.appending(path: "game/saves/a.sav"))
        try put("old", at: profile.appending(path: "previous/game"))
        try put("cache", at: profile.appending(path: "cache/x"))
        try put("rom", at: profile.appending(path: "game/rom/CT.nds"))
        let layout = SaveLayout(notCopied: ["previous", "cache"], emptyInCopy: ["cache"], removedFromCopy: ["game/rom/CT.nds"])
        try ProfileFiles(layout).duplicate(profile, to: copy)
        #expect(read(copy.appending(path: "game/saves/a.sav")) == "save")
        #expect(!FileManager.default.fileExists(atPath: copy.appending(path: "previous").path))
        #expect(names(copy.appending(path: "cache")).isEmpty)
        #expect(!FileManager.default.fileExists(atPath: copy.appending(path: "game/rom/CT.nds").path))
        #expect(read(profile.appending(path: "game/rom/CT.nds")) == "rom")
    }

    @Test func aCopyRemovesALinkToARom() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let profile = root.appending(path: "one"), copy = root.appending(path: "two")
        try FileManager.default.createDirectory(at: profile.appending(path: "game"), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(atPath: profile.appending(path: "game/rom.gba").path, withDestinationPath: "/nowhere/rom.gba")
        try ProfileFiles(SaveLayout(removedFromCopy: ["game/rom.gba"])).duplicate(profile, to: copy)
        #expect(names(copy.appending(path: "game")).isEmpty)
    }

    @Test func aCopyNeverGoesIntoAFolderThatIsThere() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let profile = root.appending(path: "one"), copy = root.appending(path: "two")
        try put("save", at: profile.appending(path: "saves/a.sav"))
        try put("mine", at: copy.appending(path: "keep.txt"))
        #expect(throws: (any Error).self) { try ProfileFiles(SaveLayout()).duplicate(profile, to: copy) }
        #expect(read(copy.appending(path: "keep.txt")) == "mine")
    }

    @Test func aFailedCopyLeavesNothing() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let copy = root.appending(path: "two")
        #expect(throws: (any Error).self) { try ProfileFiles(SaveLayout()).duplicate(root.appending(path: "missing"), to: copy) }
        #expect(!FileManager.default.fileExists(atPath: copy.path))
    }

    @Test func keepsTheWholeSaveFolderAndTheSettings() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let game = root.appending(path: "game"), kept = root.appending(path: "kept")
        try put("1", at: game.appending(path: "saves/save1"))
        try put("ini", at: game.appending(path: "config.ini"))
        let files = ProfileFiles(SaveLayout(settings: ["config.ini", "keybinds.ini"]))
        #expect(files.hasSaves(game: game))
        try files.keepSaves(game: game, in: kept)
        #expect(read(kept.appending(path: "saves/save1")) == "1")
        #expect(read(kept.appending(path: "config.ini")) == "ini")
        #expect(!files.hasSaves(game: game))
    }

    @Test func keepsOnlyMatchingSavesAndLeavesTheRom() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let game = root.appending(path: "game"), kept = root.appending(path: "kept")
        try put("sav", at: game.appending(path: "rom/CT.sav"))
        try put("state", at: game.appending(path: "rom/CT.State"))
        try put("rom", at: game.appending(path: "rom/CT.nds"))
        let files = ProfileFiles(SaveLayout(folder: "rom", files: .matching { $0.hasSuffix(".sav") || $0.hasSuffix(".state") }))
        try files.keepSaves(game: game, in: kept)
        #expect(names(kept.appending(path: "rom")) == ["CT.State", "CT.sav"])
        #expect(names(game.appending(path: "rom")) == ["CT.nds"])
    }

    @Test func noSavesIsNoSaves() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        try put("", at: root.appending(path: "saves/.DS_Store"))
        #expect(!ProfileFiles(SaveLayout()).hasSaves(game: root))
    }
}
