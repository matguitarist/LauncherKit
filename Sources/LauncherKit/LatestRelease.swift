import DownloadKit
import Foundation

/// A release a launcher downloads and installs: each launcher has its own, with the file and checksum it needs.
public protocol VersionedRelease: Codable, Equatable, Sendable {
    /// "0.4.6", without the tag's "v".
    var version: String { get }
}

/// The newest release when GitHub was last asked, with the notes of the recent ones, newest first. For an engine
/// that is downloaded; one that is built from sources uses `EngineUpdateCheck`. Keep it with `UpdateSchedule`.
public struct LatestRelease<Release: VersionedRelease>: Codable, Equatable, Sendable {
    public var release: Release
    public var notes: [VersionChanges]
    public var checkedAt: Date

    public init(release: Release, notes: [VersionChanges], checkedAt: Date = .now) {
        self.release = release
        self.notes = notes
        // Whole seconds, as the saved file has them.
        self.checkedAt = Date(timeIntervalSince1970: checkedAt.timeIntervalSince1970.rounded(.down))
    }

    public var version: String { release.version }

    public func isNewer(than installed: String) -> Bool {
        ReleaseVersion.isNewer(version, than: installed)
    }

    /// The notes of every release newer than `installed`, newest first.
    public func notes(since installed: String) -> [VersionChanges] {
        notes.filter { ReleaseVersion.isNewer($0.tag, than: installed) }
    }
}

extension VersionChanges {
    /// The published releases' notes, newest version first; drafts and test builds left out.
    public static func notes(from releases: [GitHubRelease]) -> [VersionChanges] {
        UpstreamRepo.offered(releases, includePrereleases: false)
            .map {
                let text = $0.notes.trimmingCharacters(in: .whitespacesAndNewlines)
                // No notes is "No changes listed", not changes that failed to load.
                return VersionChanges(tag: $0.version, published: $0.published, notes: text.isEmpty ? nil : text,
                                      changes: text.isEmpty ? [] : nil, page: $0.page)
            }
            .sorted { ReleaseVersion.isNewer($0.tag, than: $1.tag) }
    }
}
