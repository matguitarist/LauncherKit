import DownloadKit
import Foundation
import Testing
@testable import LauncherKit

@Suite struct EngineUpdateTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func release(_ tag: String, notes: String = "- Change") -> GitHubRelease {
        GitHubRelease(id: 1, tag: tag, name: tag, notes: notes)
    }

    private func state(_ tags: [String], position: EngineUpdateCheck.Position) async throws -> EngineUpdateState {
        try await EngineUpdateCheck.state(
            releases: tags.map { release($0) }, pinnedCommit: "pin", now: now,
            position: { #expect($0 == tags.first); return position },
            commit: { "commit-of-\($0)" }
        )
    }

    @Test func aReleaseAheadOfThePinIsAnUpdate() async throws {
        let state = try await state(["v2.4.19", "v2.4.17", "v2.4.16"], position: .ahead)
        #expect(state.update?.tag == "v2.4.19")
        #expect(state.update?.commit == "commit-of-v2.4.19")
        #expect(state.update(installedTag: "v2.4.17", pinnedCommit: "pin")?.tag == "v2.4.19")
        #expect(state.update(installedTag: nil, pinnedCommit: "pin")?.tag == "v2.4.19")
    }

    /// Mega Man X3: the launcher pins a commit made after the newest release.
    @Test(arguments: [EngineUpdateCheck.Position.behind, .identical, .diverged])
    func aReleaseThatIsNotAheadIsNotAnUpdate(position: EngineUpdateCheck.Position) async throws {
        #expect(try await state(["shared-build-20261205", "v0.1.1"], position: position).update == nil)
    }

    @Test func aProfileWithThisReleaseOrANewerOneGetsNothing() async throws {
        let state = try await state(["v2.4.19", "v2.4.17"], position: .ahead)
        #expect(state.update(installedTag: "v2.4.19", pinnedCommit: "pin") == nil)
        // Withdrawn from GitHub since it was installed.
        #expect(state.update(installedTag: "v2.4.20", pinnedCommit: "pin") == nil)
        #expect(state.update(installedTag: "v2.4.1", pinnedCommit: "pin") != nil)
    }

    @Test func publicationOrderWinsOverTagsThatAreNotVersions() async throws {
        let state = try await state(["shared-build-20261205", "v0.1.1"], position: .ahead)
        #expect(state.update(installedTag: "v0.1.1", pinnedCommit: "pin")?.tag == "shared-build-20261205")
    }

    @Test func anotherPinMakesTheAnswerOutOfDate() async throws {
        let state = try await state(["v2.4.19"], position: .ahead)
        #expect(state.update(installedTag: nil, pinnedCommit: "new-pin") == nil)
        #expect(state.isDue(pinnedCommit: "new-pin", now: now))
        #expect(!state.isDue(pinnedCommit: "pin", now: now.addingTimeInterval(3600)))
        #expect(state.isDue(pinnedCommit: "pin", now: now.addingTimeInterval(25 * 3600)))
    }

    @Test func notesCoverEveryReleaseSinceTheInstalledOne() async throws {
        let state = try await state(["v1.3", "v1.2", "v1.1", "v1.0"], position: .ahead)
        #expect(state.notes(for: "v1.3", since: "v1.1").map(\.tag) == ["v1.3", "v1.2"])
        #expect(state.notes(for: "v1.2", since: "v1.0").map(\.tag) == ["v1.2", "v1.1"])
        #expect(state.notes(for: "v1.3", since: nil).map(\.tag) == ["v1.3"])
        #expect(state.notes(for: "v1.3", since: "v0.1").map(\.tag) == ["v1.3"])
        #expect(state.notes(for: "v9", since: nil).isEmpty)
    }

    @Test func noReleasesAsksNothingElse() async throws {
        let state = try await EngineUpdateCheck.state(
            releases: [], pinnedCommit: "pin", now: now,
            position: { _ in Issue.record("asked"); return .ahead }, commit: { $0 }
        )
        #expect(state.update == nil && state.releases.isEmpty)
    }

    @Test func comparePositionDecodes() throws {
        #expect(try EngineUpdateCheck.decodePosition(Data(#"{"status":"ahead","commits":[]}"#.utf8)) == .ahead)
        #expect(throws: (any Error).self) { try EngineUpdateCheck.decodePosition(Data("{}".utf8)) }
    }
}
