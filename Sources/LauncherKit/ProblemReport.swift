import Foundation
import ProcessKit

/// Why the game stopped, and the zip a player sends with a bug report: the session log, the game's own diagnostics,
/// crash files, and an about.txt. Never a ROM, whatever it's called.
public struct ProblemReport: Sendable {
    /// Whether a file name in the game folder is one of the game's crash files.
    public var isCrashFile: @Sendable (String) -> Bool
    /// Extensions that never go in a report: ROMs, archives that may hold one, generated code.
    public var excluded: Set<String>

    public init(isCrashFile: @escaping @Sendable (String) -> Bool = ProblemReport.standardCrashFile,
                excluded: Set<String> = ProblemReport.standardExcluded) {
        self.isCrashFile = isCrashFile
        self.excluded = excluded
    }

    /// The recomp runtimes' crash reports and minidumps.
    public static let standardCrashFile: @Sendable (String) -> Bool = { name in
        (name.hasPrefix("crash_report_") && name.hasSuffix(".json")) || (name.hasPrefix("crash_minidump_") && name.hasSuffix(".dmp"))
    }

    public static let standardExcluded: Set<String> = [
        "gba", "agb", "gb", "gbc", "nds", "sfc", "smc", "n64", "z64", "v64", "iso", "xex", "bin",
        "zip", "7z", "rar", "cpp", "h",
    ]

    public enum Failure: Error, Equatable, Sendable {
        case nothingToReport
        case zipFailed
    }

    /// The crash files in the game folder now. Compared before and after a run.
    public func crashFiles(in game: URL) -> Set<String> {
        Set(((try? FileManager.default.contentsOfDirectory(atPath: game.path)) ?? []).filter(isCrashFile))
    }

    /// An exit code other than 0, or a crash file the run left, is a failure. Stop never is: the player asked for
    /// it, whatever code the game quit with.
    public static func isFailure(status: Int32, stoppedByUser: Bool, crashFilesBefore: Set<String>, after: Set<String>) -> Bool {
        if stoppedByUser { return false }
        return status != 0 || !after.subtracting(crashFilesBefore).isEmpty
    }

    /// Whether a file may go in a report.
    public func mayInclude(_ url: URL) -> Bool {
        !excluded.contains(url.pathExtension.lowercased())
    }

    /// Zips `files` (those it may include) with `about` as about.txt into `folder`, named
    /// "<game> report <date>.zip", then " 2", " 3" when taken.
    public func makeZip(files: [URL], about: String, in folder: URL, game: String, date: Date = .now) throws(Failure) -> URL {
        let fm = FileManager.default
        let files = files.filter(mayInclude)
        guard !files.isEmpty else { throw .nothingToReport }
        let stamp = date.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false))
            .replacingOccurrences(of: ":", with: "-")
        var zip = folder.appending(path: "\(game) report \(stamp).zip")
        var number = 2
        while fm.fileExists(atPath: zip.path) {
            zip = folder.appending(path: "\(game) report \(stamp) \(number).zip")
            number += 1
        }
        let staging = fm.temporaryDirectory.appending(path: "report-\(UUID())", directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: staging) }
        let aboutFile = staging.appending(path: "about.txt")
        do {
            try fm.createDirectory(at: staging, withIntermediateDirectories: true)
            try Data(about.utf8).write(to: aboutFile)
        } catch { throw .zipFailed }
        // -j: the files side by side, without the player's folder names. -q quiet.
        do {
            let output = try Shell.runSync("/usr/bin/zip", ["-q", "-j", zip.path, aboutFile.path] + files.map(\.path),
                                           options: Shell.Options(stdout: .discard, stderr: .discard))
            guard output.succeeded else { throw Failure.zipFailed }
        } catch {
            try? fm.removeItem(at: zip)
            throw .zipFailed
        }
        return zip
    }
}
