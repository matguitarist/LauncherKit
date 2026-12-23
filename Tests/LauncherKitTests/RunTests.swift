@testable import LauncherKit
import Foundation
import Testing

struct TemporaryROMTests {
    @Test func aPrivateCopyOnlyThePlayerCanRead() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let rom = try TemporaryROM.write(Data("rom".utf8), name: "../game.gba", root: root)
        let folder = try #require(rom.folder)
        #expect(rom.url.lastPathComponent == "game.gba" && rom.url.deletingLastPathComponent() == folder)
        let fm = FileManager.default
        #expect((try fm.attributesOfItem(atPath: folder.path)[.posixPermissions] as? Int) == 0o700)
        #expect((try fm.attributesOfItem(atPath: rom.url.path)[.posixPermissions] as? Int) == 0o600)
        rom.discard()
        #expect(!fm.fileExists(atPath: folder.path))
    }

    @Test func leftoversAreRemovedAndNothingElse() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        _ = try TemporaryROM.write(Data("rom".utf8), name: "game.gba", root: root)
        try put("keep", at: root.appending(path: "profiles/x"))
        TemporaryROM.removeLeftovers(in: root)
        #expect(names(root) == ["profiles"])
    }

    @Test func aFolderThatOnlyStartsWithRomIsNeverRemoved() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        for name in ["rom-hacks/patch.ips", "rom-1/x", "ROM-\(UUID().uuidString)/x", "rom-\(UUID().uuidString).txt"] {
            try put("keep", at: root.appending(path: name))
        }
        let leftover = try TemporaryROM.write(Data("rom".utf8), name: "game.gba", root: root)
        TemporaryROM.removeLeftovers(in: root)
        #expect(!FileManager.default.fileExists(atPath: try #require(leftover.folder).path))
        #expect(names(root).count == 4 && names(root).contains("rom-hacks"))
    }

    @Test func inPlaceIsNeverDeleted() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appending(path: "game.gba")
        try put("rom", at: file)
        TemporaryROM.inPlace(file).discard()
        #expect(read(file) == "rom")
    }

    @Test func degenerateNamesUseSafeFallbackFilename() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        for bad in ["", ".", "..", "/", "a/..", "..."] {
            let rom = try TemporaryROM.write(Data("rom".utf8), name: bad, root: root)
            let folder = try #require(rom.folder)
            #expect(rom.url.lastPathComponent == "rom.bin", "bad name '\(bad)' produced '\(rom.url.lastPathComponent)'")
            #expect(rom.url.deletingLastPathComponent() == folder)
            rom.discard()
        }
        let hidden = try TemporaryROM.write(Data("rom".utf8), name: ".hidden.gba", root: root)
        #expect(hidden.url.lastPathComponent == "hidden.gba")
        hidden.discard()
    }
}

struct ProblemReportTests {
    @Test func stopIsNeverAFailure() {
        #expect(!ProblemReport.isFailure(status: 15, stoppedByUser: true, crashFilesBefore: [], after: ["crash_report_1.json"]))
        #expect(ProblemReport.isFailure(status: 1, stoppedByUser: false, crashFilesBefore: [], after: []))
        #expect(ProblemReport.isFailure(status: 0, stoppedByUser: false, crashFilesBefore: [], after: ["crash_report_1.json"]))
        #expect(!ProblemReport.isFailure(status: 0, stoppedByUser: false, crashFilesBefore: ["a"], after: ["a"]))
    }

    @Test func findsCrashFiles() throws {
        let game = try makeFolder()
        defer { try? FileManager.default.removeItem(at: game) }
        try put("{}", at: game.appending(path: "crash_report_1.json"))
        try put("", at: game.appending(path: "crash_minidump_2.dmp"))
        try put("", at: game.appending(path: "config.ini"))
        #expect(ProblemReport().crashFiles(in: game) == ["crash_report_1.json", "crash_minidump_2.dmp"])
    }

    @Test func aReportZipsTheFilesButNeverARom() async throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let log = root.appending(path: "logs/session.log"), rom = root.appending(path: "game.GBA")
        try put("log", at: log)
        try put("rom", at: rom)
        let date = Date(timeIntervalSince1970: 0)
        let report = ProblemReport()
        let zip = try await report.makeZip(files: [log, rom], about: "Mac", in: root, game: "Fusion", date: date)
        let again = try await report.makeZip(files: [log], about: "Mac", in: root, game: "Fusion", date: date)
        #expect(again.lastPathComponent.hasSuffix(" 2.zip"))
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/zipinfo")
        process.arguments = ["-1", zip.path]
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        let listing = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        #expect(listing.split(separator: "\n").sorted() == ["about.txt", "session.log"])
    }

    @Test func filesWithTheSameNameAllGoIn() async throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let one = root.appending(path: "logs/a/session.log"), two = root.appending(path: "logs/b/session.log")
        let about = root.appending(path: "game/about.txt")
        try put("one", at: one)
        try put("two", at: two)
        try put("the game's own", at: about)
        let zip = try await ProblemReport().makeZip(files: [one, two, about], about: "Mac", in: root, game: "Fusion")
        #expect(try zipListing(zip) == ["about 2.txt", "about.txt", "session 2.log", "session.log"])
        #expect(try zipEntry("about.txt", in: zip) == "Mac")
        #expect(try zipEntry("about 2.txt", in: zip) == "the game's own")
        #expect(try zipEntry("session 2.log", in: zip) == "two")
    }

    @Test func theSyncTwinMakesTheSameZip() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let log = root.appending(path: "a/session.log"), other = root.appending(path: "b/session.log")
        try put("log", at: log)
        try put("other", at: other)
        let zip = try ProblemReport().makeZipSync(files: [log, other], about: "Mac", in: root, game: "Fusion")
        #expect(try zipListing(zip) == ["about.txt", "session 2.log", "session.log"])
    }

    func zipListing(_ zip: URL) throws -> [String] {
        try tool("/usr/bin/zipinfo", ["-1", zip.path]).split(separator: "\n").map(String.init).sorted()
    }

    func zipEntry(_ name: String, in zip: URL) throws -> String {
        try tool("/usr/bin/unzip", ["-p", zip.path, name])
    }

    func tool(_ path: String, _ arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }

    @Test func onlyRomsIsNothingToReport() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let rom = root.appending(path: "game.zip")
        try put("rom", at: rom)
        #expect(throws: ProblemReport.Failure.nothingToReport) {
            try ProblemReport().makeZipSync(files: [rom], about: "", in: root, game: "X")
        }
    }
}
