import DownloadKit
import Foundation
import Testing
@testable import LauncherKit

@Suite struct UpstreamUpdateTests {
    private let repo = UpstreamRepo(owner: "example", repo: "recomp")

    private func release(_ tag: String, offset: TimeInterval = 0, notes: String = "", prerelease: Bool = false, draft: Bool = false) -> GitHubRelease {
        GitHubRelease(
            id: abs(tag.hashValue) + 1,
            tag: tag,
            name: tag,
            notes: notes,
            page: URL(string: "https://github.com/example/recomp/releases/tag/\(tag)"),
            published: Date(timeIntervalSince1970: 1_700_000_000 + offset),
            isPrerelease: prerelease,
            isDraft: draft
        )
    }

    @Test func offeredFiltersDraftsAndPrereleases() {
        let list = [
            release("v1.3-test.1", offset: 300, prerelease: true),
            release("v1.2", offset: 200),
            release("v1.1-draft", offset: 100, draft: true),
            release("v1.0", offset: 0),
        ]
        #expect(UpstreamRepo.offered(list, includePrereleases: false).map(\.tag) == ["v1.2", "v1.0"])
        #expect(UpstreamRepo.offered(list, includePrereleases: true).map(\.tag) == ["v1.3-test.1", "v1.2", "v1.0"])
        #expect(UpstreamRepo.previous(to: "v1.2", in: UpstreamRepo.offered(list, includePrereleases: false))?.tag == "v1.0")
        #expect(UpstreamRepo.previous(to: "v1.0", in: UpstreamRepo.offered(list, includePrereleases: false)) == nil)
    }

    @Test func decodeBranchHeadReadsCommitAndDate() throws {
        let json = """
        {
          "sha": "abcdef1234567890abcdef1234567890abcdef12",
          "commit": {
            "message": "Fix audio crackling\\n\\nMore detail here",
            "committer": { "date": "2026-12-10T12:34:56Z" }
          }
        }
        """
        let head = try UpstreamRepo.decodeBranchHead(Data(json.utf8))
        #expect(head.sha == "abcdef1234567890abcdef1234567890abcdef12")
        #expect(head.shortSHA == "abcdef1")
        #expect(head.summary == "Fix audio crackling")
        #expect(head.date != nil)

        let listHead = try repo.decodeBranchHeadList(Data("[\(json)]".utf8))
        #expect(listHead == head)

        let fractionalJSON = """
        {
          "sha": "abcdef1234567890abcdef1234567890abcdef12",
          "commit": {
            "message": "With fractional timestamp",
            "committer": { "date": "2026-12-10T12:34:56.789Z" }
          }
        }
        """
        let fractionalHead = try UpstreamRepo.decodeBranchHead(Data(fractionalJSON.utf8))
        #expect(fractionalHead.date != nil)
    }

    @Test func safeURLConstructionEncodesSpecialCharacters() {
        #expect(repo.page.absoluteString == "https://github.com/example/recomp")
        #expect(repo.commitURL("abc123").absoluteString == "https://github.com/example/recomp/commit/abc123")
        #expect(repo.compareURL(from: "release/1.0", to: "v1.1").absoluteString == "https://github.com/example/recomp/compare/release%2F1.0...v1.1")
        #expect(repo.apiURL(pathComponents: ["commits", "refs", "tags", "v1.0/rc1"]).absoluteString == "https://api.github.com/repos/example/recomp/commits/refs/tags/v1.0%2Frc1")
    }

    @Test func changelogParsesCommitMessagesNewestFirst() {
        let messages = [
            "Merge branch 'main' into dev",
            "Fix door transition (#101)",
            "Merge pull request #102 from user/fix-audio\n\nImprove audio latency",
            "Merge feat: Add widescreen support (#103)",
        ]
        let entries = UpstreamChangelog.entries(messages: messages, repo: repo)
        #expect(entries.map(\.title) == ["Add widescreen support", "Improve audio latency", "Fix door transition"])
        #expect(entries.map(\.number) == [103, 102, 101])
        #expect(entries[0].link == URL(string: "https://github.com/example/recomp/pull/103"))
    }

    @Test func versionsPrefersMarkdownNotesAndFallsBackToCommits() async {
        let r3 = release("v1.3", offset: 300, notes: "## Highlights\n- Faster boot\n")
        let r2 = release("v1.2", offset: 200, notes: "")
        let r1 = release("v1.1", offset: 100, notes: "")
        let all = [r3, r2, r1]
        var cache: [String: [ChangeEntry]] = [:]
        var fetchedPairs: [String] = []

        let versions = await UpstreamChangelog.versions(
            repo: repo,
            installed: "v1.1",
            offered: all,
            all: all,
            cache: &cache
        ) { base, head in
            fetchedPairs.append("\(base)...\(head)")
            return [ChangeEntry(id: 0, title: "Fix crash", number: 42, link: repo.pullRequestURL(42))]
        }

        #expect(versions.count == 2)
        #expect(versions[0].tag == "v1.3")
        #expect(versions[0].hasMarkdownNotes)
        #expect(versions[0].changes == nil)
        #expect(versions[1].tag == "v1.2")
        #expect(!versions[1].hasMarkdownNotes)
        #expect(versions[1].changes?.first?.title == "Fix crash")
        #expect(fetchedPairs == ["v1.1...v1.2"])
        #expect(cache["v1.1...v1.2"]?.count == 1)
    }

    @Test func commitChangesComparesAndCaches() async {
        var cache: [String: [ChangeEntry]] = [:]
        var calls = 0
        let first = await UpstreamChangelog.commitChanges(
            repo: repo,
            installedCommit: "1111111aaaa",
            latestCommit: "2222222bbbb",
            cache: &cache
        ) { _, _ in
            calls += 1
            return [ChangeEntry(id: 0, title: "Fix PPU palette", number: nil)]
        }
        let second = await UpstreamChangelog.commitChanges(
            repo: repo,
            installedCommit: "1111111aaaa",
            latestCommit: "2222222bbbb",
            cache: &cache
        ) { _, _ in
            calls += 1
            return []
        }
        #expect(calls == 1)
        #expect(first?.tag == "2222222")
        #expect(first?.base == "1111111")
        #expect(second?.changes?.first?.title == "Fix PPU palette")
        let same = await UpstreamChangelog.commitChanges(repo: repo, installedCommit: "abc", latestCommit: "abc", cache: &cache)
        #expect(same == nil)
    }

    @Test func releaseNotesParsesBlocks() {
        let md = """
        ## What's New
        First line
        continued here.

        - Bullet one
          with continuation
        * Bullet two
        """
        let blocks = ReleaseNotes.blocks(md)
        #expect(blocks == [
            .heading("What's New"),
            .paragraph("First line continued here."),
            .bullet("Bullet one with continuation"),
            .bullet("Bullet two"),
        ])
    }

    @Test func updateScheduleThrottlesAndCaches() throws {
        let now = Date(timeIntervalSince1970: 1_700_100_000)
        #expect(UpdateSchedule.isDue(lastCheck: nil, now: now))
        #expect(!UpdateSchedule.isDue(lastCheck: now.addingTimeInterval(-3600), now: now))
        #expect(UpdateSchedule.isDue(lastCheck: now.addingTimeInterval(-25 * 3600), now: now))
        #expect(UpdateSchedule.isDue(lastCheck: now.addingTimeInterval(60), now: now))

        let tmp = FileManager.default.temporaryDirectory.appending(path: "LauncherKit-UpdateSchedule-\(UUID().uuidString)/cache.json")
        defer { try? FileManager.default.removeItem(at: tmp.deletingLastPathComponent()) }
        let sample = VersionChanges(tag: "v1.0", published: now, notes: "Hello")
        try UpdateSchedule.writeCache(sample, to: tmp)
        let loaded = UpdateSchedule.readCache(VersionChanges.self, from: tmp)
        #expect(loaded == sample)
    }
}
