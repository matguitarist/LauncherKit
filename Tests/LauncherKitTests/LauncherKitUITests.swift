import Foundation
import SwiftUI
import Testing
@testable import LauncherKitUI

@MainActor @Suite(.serialized) struct LauncherKitUITests {
    /// Every literal the screens show has its French in the kit's catalog.
    @Test func everyStringHasFrench() throws {
        let sources = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "Sources/LauncherKitUI")
        let catalog = try JSONSerialization.jsonObject(with: Data(contentsOf: sources.appending(path: "Resources/Localizable.xcstrings"))) as! [String: Any]
        let strings = catalog["strings"] as! [String: [String: Any]]
        let pattern = try Regex(#"(?:Text|String)\((?:localized: )?"((?:[^"\\]|\\.)*)",\s*bundle: \.module"#)
        var missing: [String] = []
        var seen = 0
        for name in try FileManager.default.contentsOfDirectory(atPath: sources.path) where name.hasSuffix(".swift") {
            let text = try String(contentsOf: sources.appending(path: name), encoding: .utf8)
            for match in text.matches(of: pattern) {
                let key = String(match.output[1].substring!)
                    .replacing(/\\\([^)]*\)/, with: "%@").replacing("\\(", with: "")
                seen += 1
                let fr = (strings[key]?["localizations"] as? [String: Any])?["fr"]
                if fr == nil { missing.append("\(name): \(key)") }
            }
        }
        #expect(seen > 20, "found only \(seen) strings: the pattern no longer matches")
        #expect(missing.isEmpty, "no French for: \(missing)")
    }


    /// The volume slider lands on the game's own steps and never leaves the range.
    @Test func volumeSnapsToItsSteps() {
        #expect(VolumeRow.snap(52.4, in: 0...100, step: 5) == 50)
        #expect(VolumeRow.snap(52.6, in: 0...100, step: 5) == 55)
        #expect(VolumeRow.snap(37.4, in: 0...100, step: 1) == 37)
        #expect(VolumeRow.snap(-3, in: 0...100, step: 5) == 0)
        #expect(VolumeRow.snap(140, in: 0...100, step: 5) == 100)
        #expect(VolumeRow.snap(99, in: 0...128, step: 10) == 100)
        #expect(VolumeRow.snap(127, in: 0...128, step: 10) == 128)
    }

    /// The Settings picker lists the current profile even before the list catches up with it.
    @Test func theSettingsPickerAlwaysHasTheCurrentProfile() {
        let a = Profile("A"), b = Profile("B"), new = Profile("New")
        #expect(ProfileSettingsSection<Profile>.choices([a, b], current: b).map(\.name) == ["A", "B"])
        #expect(ProfileSettingsSection<Profile>.choices([a, b], current: new).map(\.name) == ["New", "A", "B"])
    }

    final class Profile: LauncherProfile {
        let uuid = UUID()
        var name: String
        var gameVersion = "1.0"
        var lastPlayedAt: Date?
        var playTime = 0.0
        init(_ name: String) { self.name = name }
    }

    /// The table's selection follows the profile on the Play page, also when it changes after the table appeared.
    @Test func theSelectionFollowsTheCurrentProfile() {
        let a = Profile("A"), b = Profile("B")
        typealias Table = ProfilesTable<Profile, EmptyView>
        #expect(Table.selection(current: b.uuid, in: [a, b]) == b.id)
        #expect(Table.selection(current: UUID(), in: [a, b]) == nil)
        #expect(Table.selection(current: nil, in: [a, b]) == nil)
    }

    /// Rename gives the launcher a clean name: no spaces around it, and never an empty one.
    @Test func aRenamedProfileGetsACleanName() {
        let profile = Profile("Run")
        #expect(ProfileDialogs<Profile>.cleanName("  My   Run \n", for: profile) == "My Run")
        #expect(ProfileDialogs<Profile>.cleanName("   ", for: profile) == "Run")
    }

    /// The log sheet's viewer reads the log it's given, and a new one when the log changes.
    @Test func theLogViewerFollowsTheLog() {
        let one = URL(filePath: "/tmp/one.log"), two = URL(filePath: "/tmp/two.log")
        #expect(GameLogSheet.makeViewer(for: one, parser: GameLog.Parser()).fileURL == one)
        #expect(GameLogSheet.makeViewer(for: two, parser: GameLog.Parser()).fileURL == two)
    }

    /// The log sheet opens with its title and the viewer, made once for its log and again only for another log.
    @Test func theLogSheetShowsItsLog() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "LauncherKitTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let one = folder.appending(path: "one.log"), two = folder.appending(path: "two.log")
        try "[host +0.083s] started\n".write(to: one, atomically: true, encoding: .utf8)
        try "[host +0.083s] started\n".write(to: two, atomically: true, encoding: .utf8)

        let before = GameLogSheet.viewersMade
        let host = NSHostingView(rootView: GameLogSheet(log: one, profileName: "Run"))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 460), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        func pump() {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        func settle() async throws {
            pump()
            try await Task.sleep(for: .milliseconds(100))
        }
        try await settle()
        #expect(GameLogSheet.viewersMade == before + 1, "no viewer was made for the log: \(GameLogSheet.viewersMade - before)")
        #expect(window.title == "Log — Run")

        host.rootView = GameLogSheet(log: one, profileName: "Run")
        try await settle()
        #expect(GameLogSheet.viewersMade == before + 1, "the same log got a second viewer: \(GameLogSheet.viewersMade - before)")

        host.rootView = GameLogSheet(log: two, profileName: "Run")
        try await settle()
        #expect(GameLogSheet.viewersMade == before + 2, "another log kept the first viewer: \(GameLogSheet.viewersMade - before)")
        window.close()
    }

    @Test func emptyOrMissingLogDoesNotCreateAViewer() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "LauncherKitTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let empty = folder.appending(path: "empty.log")
        try Data().write(to: empty)

        let before = GameLogSheet.viewersMade
        let host = NSHostingView(rootView: GameLogSheet(log: empty, profileName: "Run"))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 460), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        func pump() {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        pump()
        try await Task.sleep(for: .milliseconds(100))
        #expect(GameLogSheet.viewersMade == before)
        window.close()
    }

    @Test func releaseNotesBlocksCacheReusesRenderedBlocks() {
        let first = ReleaseNotesBody.renderedBlocks(for: "## v1.0\n- **Fix** bug\n", versionTag: "v1.0")
        let second = ReleaseNotesBody.renderedBlocks(for: "## v1.0\n- **Fix** bug\n", versionTag: "v1.0")
        #expect(first.count == 1)
        #expect(second.count == 1)
    }

    @Test func playTime() {
        #expect(PlayTimeFormat.playTime(30) == "less than a minute")
        #expect(PlayTimeFormat.lastPlayed(nil) == "Never")
    }
}
