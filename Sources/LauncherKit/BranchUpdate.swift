import DownloadKit
import Foundation

/// The newest commit of an engine's project next to the one the launcher pins, for a project without releases.
/// Building it is a test build: nobody said it works.
public struct BranchUpdateState: Codable, Equatable, Sendable {
    public var head: UpstreamRepo.BranchHead
    public var changes: VersionChanges?
    public var checkedAt: Date

    public init(head: UpstreamRepo.BranchHead, changes: VersionChanges?, checkedAt: Date = .now) {
        self.head = head
        self.changes = changes
        self.checkedAt = checkedAt
    }

    /// The version of a profile built from the newest commit: "upstream-" and its short SHA.
    public var version: String { Self.version(of: head.sha) }

    public static func version(of commit: String) -> String { "upstream-\(commit.prefix(7))" }

    /// True when the branch moved past the pinned commit and the profile wasn't built from its newest one.
    public func hasUpdate(for installedVersion: String, pinnedCommit: String) -> Bool {
        !head.sha.isEmpty && head.sha != pinnedCommit && installedVersion != version
    }
}

public enum BranchUpdateCheck {
    /// Asks GitHub for the branch's newest commit and what changed since `pinnedCommit`. `cache` keeps the changes
    /// already asked for.
    public static func fetch(
        isolation: isolated (any Actor)? = #isolation,
        repo: UpstreamRepo,
        pinnedCommit: String,
        cache: inout [String: [ChangeEntry]],
        token: String? = GitHubRelease.environmentToken,
        options: DownloadOptions = DownloadOptions(),
        now: Date = .now
    ) async throws -> BranchUpdateState {
        let head = try await repo.latestCommit(token: token, options: options)
        let changes = await UpstreamChangelog.commitChanges(
            repo: repo, installedCommit: pinnedCommit, latestCommit: head.sha, latestDate: head.date,
            cache: &cache, token: token, options: options
        )
        return BranchUpdateState(head: head, changes: changes, checkedAt: now)
    }
}
