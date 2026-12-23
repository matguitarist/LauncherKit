import DownloadKit
import Foundation
import os

/// A GitHub repository that a launcher tracks for upstream game updates (releases or branch commits).
public struct UpstreamRepo: Codable, Hashable, Sendable {
    public var owner: String
    public var repo: String
    /// Optional branch name. When nil, `latestCommit()` queries the repository's default branch (`main`, `master`, etc.).
    public var branch: String?

    public init(owner: String, repo: String, branch: String? = nil) {
        self.owner = owner
        self.repo = repo
        self.branch = branch
    }

    public var page: URL {
        Self.httpsRoot(host: "github.com").appending(component: owner).appending(component: repo)
    }

    public func pullRequestURL(_ number: Int) -> URL {
        page.appending(component: "pull").appending(component: String(number))
    }

    public func commitURL(_ sha: String) -> URL {
        page.appending(component: "commit").appending(component: sha)
    }

    public func compareURL(from base: String, to head: String) -> URL {
        page.appending(component: "compare").appending(component: "\(base)...\(head)")
    }

    func apiURL(pathComponents: [String], queryItems: [URLQueryItem]? = nil) -> URL {
        var url = Self.httpsRoot(host: "api.github.com")
            .appending(component: "repos")
            .appending(component: owner)
            .appending(component: repo)
        for component in pathComponents {
            url = url.appending(component: component)
        }
        if let queryItems, !queryItems.isEmpty {
            url.append(queryItems: queryItems)
        }
        return url
    }

    static func githubOptions(_ options: DownloadOptions, token: String?) -> DownloadOptions {
        var opts = options
        if opts.headers["Accept"] == nil {
            opts.headers["Accept"] = "application/vnd.github+json"
        }
        if let token, !token.isEmpty, opts.headers["Authorization"] == nil {
            opts.headers["Authorization"] = "Bearer \(token)"
        }
        return opts
    }

    private static func httpsRoot(host: String) -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        return components.url ?? URL(filePath: "/")
    }

    /// Releases newest first (drafts excluded; prereleases included when `includePrereleases` is true).
    public func releases(
        limit: Int = 60,
        includePrereleases: Bool = true,
        token: String? = GitHubRelease.environmentToken,
        options: DownloadOptions = DownloadOptions()
    ) async throws -> [GitHubRelease] {
        let fetched = try await GitHubRelease.all(owner: owner, repo: repo, limit: limit, token: token, options: options)
        return Self.offered(fetched, includePrereleases: includePrereleases)
    }

    /// Filters a list of releases (newest first): drafts never, prereleases only when `includePrereleases` is true.
    public static func offered(_ releases: [GitHubRelease], includePrereleases: Bool) -> [GitHubRelease] {
        releases.filter { !$0.isDraft && (includePrereleases || !$0.isPrerelease) }
    }

    /// The release immediately before `tag` among `releases` (newest first), for "what changed in this version".
    public static func previous(to tag: String, in releases: [GitHubRelease]) -> GitHubRelease? {
        guard let index = releases.firstIndex(where: { $0.tag == tag }), index + 1 < releases.count else { return nil }
        return releases[index + 1]
    }

    /// The latest commit on a branch.
    public struct BranchHead: Codable, Equatable, Sendable {
        public var sha: String
        public var date: Date?
        public var message: String

        public init(sha: String, date: Date?, message: String) {
            self.sha = sha
            self.date = date
            self.message = message
        }

        public var shortSHA: String { String(sha.prefix(7)) }

        public var summary: String {
            message.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: true)
                .first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? ""
        }
    }

    /// Fetches the latest commit on `branch` (defaults to `self.branch`, or the repository's default branch when nil).
    public func latestCommit(
        branch: String? = nil,
        token: String? = GitHubRelease.environmentToken,
        options: DownloadOptions = DownloadOptions()
    ) async throws -> BranchHead {
        let opts = Self.githubOptions(options, token: token)
        if let target = branch ?? self.branch, !target.isEmpty {
            let url = apiURL(pathComponents: ["commits", target])
            do {
                let data = try await Download.data(from: url, options: opts)
                return try Self.decodeBranchHead(data)
            } catch DownloadError.http(let status, _) where status == 422 || status == 404 {
                // Fall through to the repository's default branch when the assumed branch name doesn't exist.
            }
        }
        let defaultURL = apiURL(pathComponents: ["commits"], queryItems: [URLQueryItem(name: "per_page", value: "1")])
        let data = try await Download.data(from: defaultURL, options: opts)
        return try decodeBranchHeadList(data)
    }

    static func decodeBranchHead(_ data: Data) throws -> BranchHead {
        let decoded = try JSONDecoder().decode(CommitResponse.self, from: data)
        return decoded.branchHead
    }

    func decodeBranchHeadList(_ data: Data) throws -> BranchHead {
        let list = try JSONDecoder().decode([CommitResponse].self, from: data)
        guard let first = list.first else {
            throw DownloadError.badResponse(apiURL(pathComponents: ["commits"], queryItems: [URLQueryItem(name: "per_page", value: "1")]))
        }
        return first.branchHead
    }

    private static let dateParsers = OSAllocatedUnfairLock(uncheckedState: (
        standard: makeISO8601(fractionalSeconds: false),
        fractional: makeISO8601(fractionalSeconds: true)
    ))

    private static func makeISO8601(fractionalSeconds: Bool) -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = fractionalSeconds
            ? [.withInternetDateTime, .withFractionalSeconds]
            : [.withInternetDateTime]
        return formatter
    }

    static func parseISO8601Date(_ text: String?) -> Date? {
        guard let text else { return nil }
        return dateParsers.withLock { formatters in
            formatters.fractional.date(from: text) ?? formatters.standard.date(from: text)
        }
    }

    private struct CommitResponse: Decodable {
        struct Commit: Decodable {
            struct Author: Decodable { let date: String? }
            let message: String
            let committer: Author?
            let author: Author?
        }
        let sha: String
        let commit: Commit

        var branchHead: BranchHead {
            let dateText = commit.committer?.date ?? commit.author?.date
            let date = UpstreamRepo.parseISO8601Date(dateText)
            return BranchHead(sha: sha, date: date, message: commit.message)
        }
    }
}
