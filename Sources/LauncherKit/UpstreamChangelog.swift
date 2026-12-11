import DownloadKit
import Foundation

/// One change merged between two releases or commits: a commit/PR title and optional PR number.
public struct ChangeEntry: Hashable, Sendable, Identifiable, Codable {
    public let id: Int
    public let title: String
    public let number: Int?
    public let link: URL?

    public init(id: Int, title: String, number: Int?, link: URL? = nil) {
        self.id = id
        self.title = title
        self.number = number
        self.link = link
    }

    /// Returns the stored link, or builds a GitHub pull request link from `repo` when `number` is present.
    public func resolvedLink(in repo: UpstreamRepo?) -> URL? {
        if let link { return link }
        guard let number, let repo else { return nil }
        return repo.pullRequestURL(number)
    }
}

/// The changes one release or branch update brought, grouped by version for update cards and What's New sheets.
public struct VersionChanges: Identifiable, Codable, Equatable, Sendable {
    /// Release tag, version string, or short commit SHA.
    public var tag: String
    public var published: Date?
    public var isPrerelease: Bool
    /// Markdown release notes, when the release carries notes of its own.
    public var notes: String?
    /// Commit/PR entries from `base` to `tag`, newest first. Nil when commit comparison failed or wasn't needed.
    public var changes: [ChangeEntry]?
    /// The version or commit these changes start after.
    public var base: String?
    /// Link to the release or compare page on GitHub.
    public var page: URL?
    /// True on the last group when there were more versions than shown: it covers those too.
    public var includesEarlier: Bool

    public var id: String { tag }

    /// True when the release includes non-empty Markdown notes.
    public var hasMarkdownNotes: Bool {
        !(notes?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    public init(
        tag: String,
        published: Date? = nil,
        isPrerelease: Bool = false,
        notes: String? = nil,
        changes: [ChangeEntry]? = nil,
        base: String? = nil,
        page: URL? = nil,
        includesEarlier: Bool = false
    ) {
        self.tag = tag
        self.published = published
        self.isPrerelease = isPrerelease
        self.notes = notes
        self.changes = changes
        self.base = base
        self.page = page
        self.includesEarlier = includesEarlier
    }
}

/// Markdown release notes parsed into blocks (headings, paragraphs, and bullets) so any launcher can lay them out cleanly.
public enum ReleaseNotes {
    public enum Block: Equatable, Sendable {
        case heading(String)
        case paragraph(String)
        case bullet(String)
    }

    public static func blocks(_ text: String) -> [Block] {
        var blocks: [Block] = []
        var current: Block?
        func flush() {
            if let current { blocks.append(current) }
            current = nil
        }
        for raw in text.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty {
                flush()
                continue
            }
            if line.hasPrefix("#") {
                flush()
                blocks.append(.heading(line.drop { $0 == "#" }.trimmingCharacters(in: .whitespaces)))
            } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
                flush()
                current = .bullet(String(line.dropFirst(2)))
            } else {
                switch current {
                case .bullet(let existing) where raw.first == " " || raw.first == "\t":
                    current = .bullet(existing + " " + line)
                case .paragraph(let existing):
                    current = .paragraph(existing + " " + line)
                default:
                    flush()
                    current = .paragraph(line)
                }
            }
        }
        flush()
        return blocks
    }
}

/// Builds versioned changelogs from GitHub release notes or commit comparisons (`base...head`).
public enum UpstreamChangelog {
    /// The most versions listed one by one; older ones fold into the last group.
    public static let maxVersions = 20

    /// Entries from commit messages listed oldest first (as GitHub's compare API returns them), returned newest first.
    public static func entries(messages: [String], repo: UpstreamRepo? = nil) -> [ChangeEntry] {
        var found: [(String, Int?)] = []
        for message in messages {
            let lines = message.split(separator: "\n", omittingEmptySubsequences: true)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            guard let first = lines.first else { continue }
            if let match = first.wholeMatch(of: /Merge pull request #(\d+) from \S+/) {
                // GitHub's own merge: the PR title is on the next line.
                if let title = lines.dropFirst().first {
                    found.append((title, Int(match.1)))
                }
            } else if let match = first.wholeMatch(of: /Merge [^:]+:\s*(.+)/) {
                found.append(splitPRNumber(String(match.1)))
            } else if !first.hasPrefix("Merge ") {
                found.append(splitPRNumber(first))
            }
        }
        return found.reversed().enumerated().map { index, item in
            let link = item.1.flatMap { num in repo?.pullRequestURL(num) }
            return ChangeEntry(id: index, title: item.0, number: item.1, link: link)
        }
    }

    /// "Fixes the door (#4765)" -> ("Fixes the door", 4765).
    static func splitPRNumber(_ title: String) -> (String, Int?) {
        if let match = title.wholeMatch(of: /(.+?)\s*\(#(\d+)\)/) {
            return (String(match.1), Int(match.2))
        }
        return (title, nil)
    }

    /// Fetches the commits from `base` to `head` (two tags or commit SHAs), newest first.
    public static func fetchCommits(
        in repo: UpstreamRepo,
        from base: String,
        to head: String,
        token: String? = GitHubRelease.environmentToken,
        options: DownloadOptions = DownloadOptions()
    ) async throws -> [ChangeEntry] {
        var opts = options
        opts.headers["Accept"] = "application/vnd.github+json"
        if let token, !token.isEmpty {
            opts.headers["Authorization"] = "Bearer \(token)"
        }
        let safeBase = base.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? base
        let safeHead = head.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? head
        let url = URL(string: "https://api.github.com/repos/\(repo.owner)/\(repo.repo)/compare/\(safeBase)...\(safeHead)")!
        let data = try await Download.data(from: url, options: opts)
        return entries(messages: try decodeCompareMessages(data), repo: repo)
    }

    static func decodeCompareMessages(_ data: Data) throws -> [String] {
        struct Compare: Decodable {
            struct Item: Decodable {
                struct Commit: Decodable { let message: String }
                let commit: Commit
            }
            let commits: [Item]
        }
        return try JSONDecoder().decode(Compare.self, from: data).commits.map(\.commit.message)
    }

    /// Each offered release newer than `installed`, newest first, as `(release, base, includesEarlier)` triples.
    /// When `installed` is nil, returns the newest release compared against the one before it.
    public static func steps(
        installed: String?,
        offered: [GitHubRelease],
        all: [GitHubRelease]
    ) -> [(release: GitHubRelease, base: String, includesEarlier: Bool)] {
        guard let latest = offered.first else { return [] }
        guard let installed else {
            guard let before = UpstreamRepo.previous(to: latest.tag, in: offered) else { return [] }
            return [(latest, before.tag, false)]
        }
        let installedDate = all.first { $0.tag == installed }?.published
        var newer: [GitHubRelease] = []
        for release in offered {
            if release.tag == installed { break }
            if let installedDate, let date = release.published, date <= installedDate { break }
            newer.append(release)
        }
        let shown = Array(newer.prefix(maxVersions))
        return shown.enumerated().map { index, release in
            let isLast = index == shown.count - 1
            return (release, isLast ? installed : shown[index + 1].tag, isLast && newer.count > shown.count)
        }
    }

    /// Builds `VersionChanges` for every newer release. Uses the release's own Markdown notes when present;
    /// otherwise falls back to commit-compare entries (cached by `"base...tag"`).
    public static func versions(
        isolation: isolated (any Actor)? = #isolation,
        repo: UpstreamRepo,
        installed: String?,
        offered: [GitHubRelease],
        all: [GitHubRelease],
        cache: inout [String: [ChangeEntry]],
        fetch: ((String, String) async throws -> [ChangeEntry])? = nil
    ) async -> [VersionChanges] {
        let fetchCommits = fetch ?? { base, head in
            try await Self.fetchCommits(in: repo, from: base, to: head)
        }
        var out: [VersionChanges] = []
        for step in steps(installed: installed, offered: offered, all: all) {
            let trimmedNotes = step.release.notes.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedNotes.isEmpty {
                out.append(VersionChanges(
                    tag: step.release.tag,
                    published: step.release.published,
                    isPrerelease: step.release.isPrerelease,
                    notes: trimmedNotes,
                    changes: nil,
                    base: step.base,
                    page: step.release.page,
                    includesEarlier: step.includesEarlier
                ))
            } else {
                let key = "\(step.base)...\(step.release.tag)"
                var changes = cache[key]
                if changes == nil, let fetched = try? await fetchCommits(step.base, step.release.tag) {
                    changes = fetched
                    cache[key] = fetched
                }
                out.append(VersionChanges(
                    tag: step.release.tag,
                    published: step.release.published,
                    isPrerelease: step.release.isPrerelease,
                    notes: nil,
                    changes: changes,
                    base: step.base,
                    page: step.release.page ?? repo.compareURL(from: step.base, to: step.release.tag),
                    includesEarlier: step.includesEarlier
                ))
            }
        }
        return out
    }

    /// Builds a single `VersionChanges` comparing `installedCommit` to `latestCommit` on a branch-tracked repo.
    public static func commitChanges(
        isolation: isolated (any Actor)? = #isolation,
        repo: UpstreamRepo,
        installedCommit: String,
        latestCommit: String,
        latestDate: Date? = nil,
        isPrerelease: Bool = true,
        cache: inout [String: [ChangeEntry]],
        fetch: ((String, String) async throws -> [ChangeEntry])? = nil
    ) async -> VersionChanges? {
        guard !installedCommit.isEmpty, !latestCommit.isEmpty, installedCommit != latestCommit else { return nil }
        let fetchCommits = fetch ?? { base, head in
            try await Self.fetchCommits(in: repo, from: base, to: head)
        }
        let key = "\(installedCommit)...\(latestCommit)"
        var changes = cache[key]
        if changes == nil, let fetched = try? await fetchCommits(installedCommit, latestCommit) {
            changes = fetched
            cache[key] = fetched
        }
        return VersionChanges(
            tag: String(latestCommit.prefix(7)),
            published: latestDate,
            isPrerelease: isPrerelease,
            notes: nil,
            changes: changes,
            base: String(installedCommit.prefix(7)),
            page: repo.compareURL(from: installedCommit, to: latestCommit),
            includesEarlier: false
        )
    }
}
