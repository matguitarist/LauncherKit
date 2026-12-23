import AppShellKit
import LauncherKit
import SwiftUI

/// A new upstream version card: version heading, date, optional test-build pill, Update action, and grouped changelog.
public struct UpdateCard: View {
    let tag: String
    let title: String?
    let published: Date?
    let isTest: Bool
    let versions: [VersionChanges]
    let repo: UpstreamRepo?
    let buttonTitle: String
    let buttonDisabled: Bool
    let buttonHelp: String
    let accent: Color
    let accentText: Color
    let onAccent: Color
    let onUpdate: () -> Void

    public init(
        tag: String,
        title: String? = nil,
        published: Date? = nil,
        isTest: Bool = false,
        versions: [VersionChanges],
        repo: UpstreamRepo? = nil,
        buttonTitle: String? = nil,
        buttonDisabled: Bool = false,
        buttonHelp: String? = nil,
        accent: Color = .accentColor,
        accentText: Color = .accentColor,
        onAccent: Color = .white,
        onUpdate: @escaping () -> Void
    ) {
        self.tag = tag
        self.title = title
        self.published = published
        self.isTest = isTest
        self.versions = versions
        self.repo = repo
        self.buttonTitle = buttonTitle ?? String(localized: "Update", bundle: .module)
        self.buttonDisabled = buttonDisabled
        self.buttonHelp = buttonHelp ?? String(localized: "Install this version", bundle: .module)
        self.accent = accent
        self.accentText = accentText
        self.onAccent = onAccent
        self.onUpdate = onUpdate
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "arrow.down.circle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(onAccent)
                    .frame(width: 32, height: 32)
                    .background(accent.gradient, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    if let title {
                        Text(title).font(.headline)
                    } else {
                        Text("Version \(tag) is available", bundle: .module).font(.headline)
                    }
                    HStack(spacing: 8) {
                        if let published {
                            Text(published.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(.app)))
                                .foregroundStyle(.secondary)
                        }
                        if isTest {
                            TestBuildPill()
                        }
                        if versions.count > 1 {
                            let count = String(versions.count)
                            Text("\(count) versions since yours", bundle: .module)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .font(.callout)
                }

                Spacer(minLength: 12)

                Button(buttonTitle, action: onUpdate)
                    .buttonStyle(.borderedProminent)
                    .disabled(buttonDisabled)
                    .help(buttonHelp)
            }

            ForEach(versions) { version in
                Divider()
                VersionChangelogSection(version: version, repo: repo, accentText: accentText)
            }
        }
        .padding(16)
        .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 16, style: .continuous))
    }
}

/// One version's heading (tag, date, optional test-build pill) and its changes (Markdown notes or PR/commit list).
public struct VersionChangelogSection: View {
    let version: VersionChanges
    let repo: UpstreamRepo?
    let accentText: Color

    public init(version: VersionChanges, repo: UpstreamRepo? = nil, accentText: Color = .accentColor) {
        self.version = version
        self.repo = repo
        self.accentText = accentText
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: version.tag).font(.subheadline.weight(.semibold))
                if let published = version.published {
                    Text(published.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(.app)))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                if version.isPrerelease {
                    TestBuildPill()
                }
                if version.includesEarlier, let base = version.base {
                    Text("and earlier versions since \(base)", bundle: .module)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }

            if version.hasMarkdownNotes, let notes = version.notes {
                ReleaseNotesBody(text: notes, versionTag: version.tag)
            } else if let changes = version.changes {
                if changes.isEmpty {
                    Text("No changes listed.", bundle: .module).foregroundStyle(.secondary)
                } else {
                    ChangeListView(changes: changes, repo: repo, accentText: accentText)
                }
            } else {
                Text("These changes couldn't be loaded. They'll be tried again at the next check.", bundle: .module)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// A quiet card showing what changed in one version (either commit/PR entries or Markdown release notes).
public struct ChangesCard: View {
    let title: String
    let changes: [ChangeEntry]
    let notes: String?
    let versionTag: String?
    let repo: UpstreamRepo?
    let accentText: Color

    public init(
        title: String,
        changes: [ChangeEntry],
        repo: UpstreamRepo? = nil,
        accentText: Color = .accentColor
    ) {
        self.title = title
        self.changes = changes
        self.notes = nil
        self.versionTag = nil
        self.repo = repo
        self.accentText = accentText
    }

    public init(
        title: String,
        notes: String,
        versionTag: String? = nil,
        accentText: Color = .accentColor
    ) {
        self.title = title
        self.changes = []
        self.notes = notes
        self.versionTag = versionTag
        self.repo = nil
        self.accentText = accentText
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            if let notes, !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ReleaseNotesBody(text: notes, versionTag: versionTag)
            } else if changes.isEmpty {
                Text("No changes listed.", bundle: .module).foregroundStyle(.secondary)
            } else {
                ChangeListView(changes: changes, repo: repo, accentText: accentText)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.25), in: .rect(cornerRadius: 16, style: .continuous))
    }
}

/// Pull requests or commits, newest first, each with an optional clickable `#1234` GitHub link.
public struct ChangeListView: View {
    let changes: [ChangeEntry]
    let repo: UpstreamRepo?
    let accentText: Color
    let limit: Int
    @State private var showsAll = false

    public init(changes: [ChangeEntry], repo: UpstreamRepo? = nil, accentText: Color = .accentColor, limit: Int = 15) {
        self.changes = changes
        self.repo = repo
        self.accentText = accentText
        self.limit = limit
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(showsAll ? changes : Array(changes.prefix(limit))) { change in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "circle.fill")
                        .font(.system(size: 5))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                    Text(change.title)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let number = change.number, let link = change.resolvedLink(in: repo) {
                        Link(destination: link) { Text(verbatim: "#\(number)") }
                            .font(.callout.monospacedDigit())
                            .foregroundStyle(accentText)
                            .help(String(localized: "Open this change on GitHub", bundle: .module))
                    }
                }
            }
            if changes.count > limit {
                let total = String(changes.count)
                Button {
                    showsAll.toggle()
                } label: {
                    if showsAll {
                        Text("Show Fewer", bundle: .module)
                    } else {
                        Text("Show All \(total) Changes", bundle: .module)
                    }
                }
                .buttonStyle(.link)
            }
        }
    }
}

/// Quiet footer showing when the launcher last checked for a new version, or why it couldn't.
public struct UpdateCheckStatus: View {
    let isChecking: Bool
    let error: String?
    let lastChecked: Date?
    let updateAvailable: Bool

    public init(isChecking: Bool, error: String?, lastChecked: Date?, updateAvailable: Bool) {
        self.isChecking = isChecking
        self.error = error
        self.lastChecked = lastChecked
        self.updateAvailable = updateAvailable
    }

    public var body: some View {
        Group {
            if isChecking {
                Label {
                    Text("Looking for a new version…", bundle: .module)
                } icon: {
                    Image(systemName: "arrow.clockwise")
                }
            } else if let error {
                Label {
                    Text("Couldn't look for a new version: \(error)", bundle: .module)
                } icon: {
                    Image(systemName: "wifi.exclamationmark")
                }
            } else if let lastChecked {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    let relative = lastChecked.formatted(
                        Date.RelativeFormatStyle(presentation: .named).locale(.app)
                    )
                    let _ = context.date
                    Label {
                        if updateAvailable {
                            Text("Checked \(relative)", bundle: .module)
                        } else {
                            Text("Up to date. Checked \(relative)", bundle: .module)
                        }
                    } icon: {
                        Image(systemName: "checkmark.circle")
                    }
                }
            }
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }
}

/// Small capsule badge for pre-release / test builds.
private struct TestBuildPill: View {
    var body: some View {
        Label {
            Text("Test build", bundle: .module)
        } icon: {
            Image(systemName: "flask")
        }
        .font(.caption)
        .labelStyle(.titleAndIcon)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
        .background(.quaternary.opacity(0.6), in: Capsule())
    }
}
