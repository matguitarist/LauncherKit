import DownloadKit
import Foundation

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
        URL(string: "https://github.com/\(owner)/\(repo)")!
    }

    public func pullRequestURL(_ number: Int) -> URL {
        URL(string: "https://github.com/\(owner)/\(repo)/pull/\(number)")!
    }

    public func commitURL(_ sha: String) -> URL {
        URL(string: "https://github.com/\(owner)/\(repo)/commit/\(sha)")!
    }

    public func compareURL(from base: String, to head: String) -> URL {
        let safeBase = base.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? base
        let safeHead = head.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? head
        return URL(string: "https://github.com/\(owner)/\(repo)/compare/\(safeBase)...\(safeHead)")!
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
        var opts = options
        opts.headers["Accept"] = "application/vnd.github+json"
        if let token, !token.isEmpty {
            opts.headers["Authorization"] = "Bearer \(token)"
        }
        if let target = branch ?? self.branch, !target.isEmpty {
            let encodedBranch = target.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? target
            let url = URL(string: "https://api.github.com/repos/\(owner)/\(repo)/commits/\(encodedBranch)")!
            do {
                let data = try await Download.data(from: url, options: opts)
                return try Self.decodeBranchHead(data)
            } catch DownloadError.http(let status, _) where status == 422 || status == 404 {
                // Fall through to the repository's default branch when the assumed branch name doesn't exist.
            }
        }
        let defaultURL = URL(string: "https://api.github.com/repos/\(owner)/\(repo)/commits?per_page=1")!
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
            throw DownloadError.badResponse(URL(string: "https://api.github.com/repos/\(owner)/\(repo)/commits?per_page=1")!)
        }
        return first.branchHead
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
            let date = dateText.flatMap { ISO8601DateFormatter().date(from: $0) }
            return BranchHead(sha: sha, date: date, message: commit.message)
        }
    }
}
