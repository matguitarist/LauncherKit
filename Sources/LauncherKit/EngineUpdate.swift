import DownloadKit
import Foundation

/// A published release of a game's engine that is newer than the commit the launcher pins.
public struct EngineUpdate: Codable, Equatable, Sendable {
    /// The release's tag ("v2.4.19"), also the version a profile built from it has.
    public var tag: String
    /// The commit the tag points at: what to build, so a tag moved later changes nothing.
    public var commit: String
    public var published: Date?
    public var page: URL?

    public init(tag: String, commit: String, published: Date? = nil, page: URL? = nil) {
        self.tag = tag
        self.commit = commit
        self.published = published
        self.page = page
    }
}

/// What GitHub answered for one game: a newer release, if any, and the notes of the recent ones.
public struct EngineUpdateState: Codable, Equatable, Sendable {
    /// The pinned commit the releases were compared with. Another pin makes the answer out of date.
    public var pinnedCommit: String
    public var update: EngineUpdate?
    /// The recent releases with their notes, newest first.
    public var releases: [VersionChanges]
    public var checkedAt: Date

    public init(pinnedCommit: String, update: EngineUpdate? = nil, releases: [VersionChanges] = [], checkedAt: Date = .now) {
        self.pinnedCommit = pinnedCommit
        self.update = update
        self.releases = releases
        self.checkedAt = checkedAt
    }

    /// True when the answer is for another pin, a day old, or from the future.
    public func isDue(pinnedCommit: String, interval: TimeInterval = UpdateSchedule.defaultInterval, now: Date = .now) -> Bool {
        pinnedCommit != self.pinnedCommit || UpdateSchedule.isDue(lastCheck: checkedAt, interval: interval, now: now)
    }

    /// The update to offer to a profile built from the release `installedTag` (nil when it isn't known), or nil when
    /// the profile has that release or a newer one, or when the launcher now pins another commit.
    public func update(installedTag: String?, pinnedCommit: String) -> EngineUpdate? {
        guard pinnedCommit == self.pinnedCommit, let update else { return nil }
        guard let installedTag else { return update }
        if EngineUpdateCheck.isVersionTag(installedTag), EngineUpdateCheck.isVersionTag(update.tag) {
            return ReleaseVersion.isNewer(update.tag, than: installedTag) ? update : nil
        }
        // The order of publication when tags aren't version numbers ("shared-build-20261205").
        if let installed = releases.firstIndex(where: { $0.tag == installedTag }),
           let offered = releases.firstIndex(where: { $0.tag == update.tag }) {
            return offered < installed ? update : nil
        }
        return installedTag == update.tag || ReleaseVersion.isNewer(installedTag, than: update.tag) ? nil : update
    }

    /// The notes from `tag` back to the release after `installedTag`, newest first. Only those of `tag` when
    /// `installedTag` isn't in the list.
    public func notes(for tag: String, since installedTag: String?) -> [VersionChanges] {
        guard let first = releases.firstIndex(where: { $0.tag == tag }) else { return [] }
        guard let last = releases.firstIndex(where: { $0.tag == installedTag }), last > first else { return [releases[first]] }
        return Array(releases[first..<last])
    }
}

/// Looks for a published release newer than the commit a launcher pins. The newest release is compared commit by
/// commit, not by date: a launcher can pin a commit made after the last release, which must not be offered as an update.
public enum EngineUpdateCheck {
    /// How a release stands next to the pinned commit, in the words of GitHub's compare API.
    public enum Position: String, Codable, Sendable {
        case ahead, behind, identical, diverged
    }

    public static func fetch(
        repo: UpstreamRepo,
        pinnedCommit: String,
        limit: Int = 20,
        includePrereleases: Bool = false,
        token: String? = GitHubRelease.environmentToken,
        options: DownloadOptions = DownloadOptions(),
        now: Date = .now
    ) async throws -> EngineUpdateState {
        // Fetch at least 100 releases in one API call so stable releases buried behind >20 nightlies are still found.
        let initialLimit = max(limit, 100)
        var raw = try await GitHubRelease.all(owner: repo.owner, repo: repo.repo, limit: initialLimit, token: token, options: options)
        var releases = UpstreamRepo.offered(raw, includePrereleases: includePrereleases)
        if !includePrereleases, releases.count < limit, raw.count == initialLimit {
            raw = try await GitHubRelease.all(owner: repo.owner, repo: repo.repo, limit: max(limit * 10, 300), token: token, options: options)
            releases = UpstreamRepo.offered(raw, includePrereleases: false)
        }
        releases = Array(releases.prefix(limit))
        return try await state(
            releases: releases, pinnedCommit: pinnedCommit, now: now,
            position: { try await position(of: $0, from: pinnedCommit, in: repo, token: token, options: options) },
            commit: { try await commit(of: $0, in: repo, token: token, options: options) }
        )
    }

    /// True when `tag` starts with a version digit (with optional leading `v`/`V`), distinguishing semver tags
    /// from non-version tags like `"shared-build-20261205"`.
    static func isVersionTag(_ tag: String) -> Bool {
        let trimmed = ReleaseVersion.trimmed(tag)
        guard let first = trimmed.first else { return false }
        return first.isASCII && first.isNumber
    }

    /// Picks the newest release: when tags are versioned, compares `ReleaseVersion` so a maintenance backport
    /// published after a newer minor release never hides the newer release; otherwise preserves publication order.
    static func newestRelease(in releases: [GitHubRelease]) -> GitHubRelease? {
        guard let first = releases.first else { return nil }
        guard isVersionTag(first.tag) else { return first }
        var best = first
        for release in releases.dropFirst() where isVersionTag(release.tag) {
            if ReleaseVersion.isNewer(release.tag, than: best.tag) {
                best = release
            }
        }
        return best
    }

    /// The answer for `releases` (newest first), with GitHub's two other questions passed in for tests.
    static func state(
        releases: [GitHubRelease],
        pinnedCommit: String,
        now: Date,
        position: (String) async throws -> Position,
        commit: (String) async throws -> String
    ) async throws -> EngineUpdateState {
        var update: EngineUpdate?
        if let newest = newestRelease(in: releases), try await position(newest.tag) == .ahead {
            update = EngineUpdate(tag: newest.tag, commit: try await commit(newest.tag), published: newest.published, page: newest.page)
        }
        let notes = releases.map { release in
            let text = release.notes.trimmingCharacters(in: .whitespacesAndNewlines)
            return VersionChanges(tag: release.tag, published: release.published, isPrerelease: release.isPrerelease,
                                  notes: text.isEmpty ? nil : text, changes: text.isEmpty ? [] : nil, page: release.page)
        }
        return EngineUpdateState(pinnedCommit: pinnedCommit, update: update, releases: notes,
                                 checkedAt: Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.down)))
    }

    static func position(of tag: String, from base: String, in repo: UpstreamRepo, token: String?,
                         options: DownloadOptions) async throws -> Position {
        let url = repo.apiURL(pathComponents: ["compare", "\(base)...\(tag)"],
                              queryItems: [URLQueryItem(name: "per_page", value: "1")])
        return try decodePosition(try await Download.data(from: url, options: UpstreamRepo.githubOptions(options, token: token)))
    }

    /// The commit of exactly this tag. Never the default branch's, unlike `UpstreamRepo.latestCommit`.
    static func commit(of tag: String, in repo: UpstreamRepo, token: String?, options: DownloadOptions) async throws -> String {
        let url = repo.apiURL(pathComponents: ["commits", "refs", "tags", tag])
        return try UpstreamRepo.decodeBranchHead(
            try await Download.data(from: url, options: UpstreamRepo.githubOptions(options, token: token))
        ).sha
    }

    static func decodePosition(_ data: Data) throws -> Position {
        struct Compare: Decodable { let status: Position }
        return try JSONDecoder().decode(Compare.self, from: data).status
    }
}
