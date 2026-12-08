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

    @Test func inPlaceIsNeverDeleted() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appending(path: "game.gba")
        try put("rom", at: file)
        TemporaryROM.inPlace(file).discard()
        #expect(read(file) == "rom")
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

    @Test func aReportZipsTheFilesButNeverARom() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let log = root.appending(path: "logs/session.log"), rom = root.appending(path: "game.GBA")
        try put("log", at: log)
        try put("rom", at: rom)
        let date = Date(timeIntervalSince1970: 0)
        let report = ProblemReport()
        let zip = try report.makeZip(files: [log, rom], about: "Mac", in: root, game: "Fusion", date: date)
        let again = try report.makeZip(files: [log], about: "Mac", in: root, game: "Fusion", date: date)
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

    @Test func onlyRomsIsNothingToReport() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let rom = root.appending(path: "game.zip")
        try put("rom", at: rom)
        #expect(throws: ProblemReport.Failure.nothingToReport) {
            try ProblemReport().makeZip(files: [rom], about: "", in: root, game: "X")
        }
    }
}
