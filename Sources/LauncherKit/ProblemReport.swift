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
    /// "<game> report <date>.zip", then " 2", " 3" when taken. The files sit side by side at the root of the zip,
    /// without the player's folder names; two with the same name (or one called about.txt) become "name 2.ext".
    public func makeZip(files: [URL], about: String, in folder: URL, game: String, date: Date = .now) async throws(Failure) -> URL {
        let work = try prepare(files: files, about: about, in: folder, game: game, date: date)
        defer { try? FileManager.default.removeItem(at: work.staging) }
        let output = try? await Shell.run("/usr/bin/zip", work.arguments, options: Self.zipOptions)
        return try finish(work, succeeded: output?.succeeded == true)
    }

    /// `makeZip` for code that can't wait: blocks the thread until zip is done.
    public func makeZipSync(files: [URL], about: String, in folder: URL, game: String, date: Date = .now) throws(Failure) -> URL {
        let work = try prepare(files: files, about: about, in: folder, game: game, date: date)
        defer { try? FileManager.default.removeItem(at: work.staging) }
        let output = try? Shell.runSync("/usr/bin/zip", work.arguments, options: Self.zipOptions)
        return try finish(work, succeeded: output?.succeeded == true)
    }

    /// The blocking `makeZip` of 0.3.0, kept so a launcher calling it from synchronous code still builds.
    @available(*, deprecated, renamed: "makeZipSync(files:about:in:game:date:)")
    public func makeZip(files: [URL], about: String, in folder: URL, game: String, date: Date = .now) throws(Failure) -> URL {
        try makeZipSync(files: files, about: about, in: folder, game: game, date: date)
    }

    private static let zipOptions = Shell.Options(stdout: .discard, stderr: .discard)

    private struct Work {
        var zip: URL
        var staging: URL
        var arguments: [String]
    }

    /// Picks the zip's name and stages about.txt and the files under unique names (APFS clones where it can).
    private func prepare(files: [URL], about: String, in folder: URL, game: String, date: Date) throws(Failure) -> Work {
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
        do {
            try fm.createDirectory(at: staging, withIntermediateDirectories: true)
            var taken: Set<String> = ["about.txt"]
            var staged = [staging.appending(path: "about.txt")]
            try Data(about.utf8).write(to: staged[0])
            for file in files {
                let name = Self.uniqueName(file.lastPathComponent, taken: &taken)
                let copy = staging.appending(path: name)
                try fm.copyItem(at: file, to: copy)
                staged.append(copy)
            }
            // -j: the staged files side by side. -q quiet.
            return Work(zip: zip, staging: staging, arguments: ["-q", "-j", zip.path] + staged.map(\.path))
        } catch {
            try? fm.removeItem(at: staging)
            throw .zipFailed
        }
    }

    private func finish(_ work: Work, succeeded: Bool) throws(Failure) -> URL {
        guard succeeded else {
            try? FileManager.default.removeItem(at: work.zip)
            throw .zipFailed
        }
        return work.zip
    }

    /// "session.log", then "session 2.log", "session 3.log"; compared without case, as APFS and zip readers do.
    static func uniqueName(_ name: String, taken: inout Set<String>) -> String {
        let ext = (name as NSString).pathExtension
        let stem = (name as NSString).deletingPathExtension
        var candidate = name
        var number = 2
        while taken.contains(candidate.lowercased()) {
            candidate = ext.isEmpty ? "\(stem) \(number)" : "\(stem) \(number).\(ext)"
            number += 1
        }
        taken.insert(candidate.lowercased())
        return candidate
    }
}
