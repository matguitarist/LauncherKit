import LauncherKit
import SwiftUI

/// "MegaManXSNESRecomp v2.4.19 is available" on the Play page, with What's New and Update. The launcher says when
/// Update is off and why; What's New opens the notes of every release since the profile's.
public struct EngineUpdateBanner: View {
    @State private var ownShowsNotes = false
    let outerShowsNotes: Binding<Bool>?
    let note: String?
    let engine: String
    let version: String
    let isTested: Bool
    let installedVersion: String?
    let versions: [VersionChanges]
    let repo: UpstreamRepo?
    let disabledReason: String?
    let accentText: Color
    let onUpdate: () -> Void

    /// - Parameters:
    ///   - engine: The engine's name, as its project writes it.
    ///   - isTested: The launcher pins this version. Otherwise the banner says it isn't tested yet.
    ///   - note: What stays through the update, when the launcher says it in its own words.
    ///   - showsNotes: Opens What's New from outside (a menu item, a snapshot).
    ///   - disabledReason: Why Update can't be pressed now ("Quit the game to update"), or nil when it can.
    public init(
        engine: String,
        version: String,
        isTested: Bool = true,
        note: String? = nil,
        installedVersion: String? = nil,
        versions: [VersionChanges] = [],
        repo: UpstreamRepo? = nil,
        disabledReason: String? = nil,
        accentText: Color = .accentColor,
        showsNotes: Binding<Bool>? = nil,
        onUpdate: @escaping () -> Void
    ) {
        self.engine = engine
        self.version = version
        self.isTested = isTested
        self.note = note
        outerShowsNotes = showsNotes
        self.installedVersion = installedVersion
        self.versions = versions
        self.repo = repo
        self.disabledReason = disabledReason
        self.accentText = accentText
        self.onUpdate = onUpdate
    }

    private var showsNotes: Binding<Bool> { outerShowsNotes ?? $ownShowsNotes }

    public var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.title2)
                .foregroundStyle(accentText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("\(engine) \(version) is available", bundle: .module)
                    .font(.headline)
                Group {
                    if let note {
                        Text(note)
                    } else if isTested {
                        Text("Your saves, settings and mods stay.", bundle: .module)
                    } else {
                        Text("Not tested with this launcher yet. Your saves, settings and mods stay.", bundle: .module)
                    }
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 12)
            if !versions.isEmpty {
                Button { showsNotes.wrappedValue = true } label: { Text("What's New", bundle: .module) }
                    .fixedSize()
            }
            Button(action: onUpdate) { Text("Update", bundle: .module) }
                .buttonStyle(.borderedProminent)
                .fixedSize()
                .disabled(disabledReason != nil)
                .help(disabledReason ?? String(localized: "Install this version", bundle: .module))
        }
        .padding(16)
        .frame(maxWidth: 560)
        .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .contain)
        .sheet(isPresented: showsNotes) {
            WhatsNewSheet(
                title: String(localized: "What's New in \(engine) \(version)", bundle: .module),
                installedVersion: installedVersion,
                versions: versions,
                repo: repo,
                accentText: accentText,
                onUpdate: disabledReason == nil ? onUpdate : nil
            )
        }
    }
}

/// New commits in the project of an engine without releases. With test builds on, the newest one with its changes
/// and Update; with them off, a line that says where to turn them on, and What's New.
public struct BranchUpdateBanner: View {
    @State private var showsNotes = false
    let engine: String
    let state: BranchUpdateState
    let installedVersion: String
    let offersTestBuilds: Bool
    let repo: UpstreamRepo?
    let disabledReason: String?
    let accent: Color
    let accentText: Color
    let onAccent: Color
    let onUpdate: () -> Void

    public init(
        engine: String,
        state: BranchUpdateState,
        installedVersion: String,
        offersTestBuilds: Bool,
        repo: UpstreamRepo? = nil,
        disabledReason: String? = nil,
        accent: Color = .accentColor,
        accentText: Color = .accentColor,
        onAccent: Color = .white,
        onUpdate: @escaping () -> Void
    ) {
        self.engine = engine
        self.state = state
        self.installedVersion = installedVersion
        self.offersTestBuilds = offersTestBuilds
        self.repo = repo
        self.disabledReason = disabledReason
        self.accent = accent
        self.accentText = accentText
        self.onAccent = onAccent
        self.onUpdate = onUpdate
    }

    private var versions: [VersionChanges] { state.changes.map { [$0] } ?? [] }

    public var body: some View {
        if offersTestBuilds {
            UpdateCard(
                tag: state.head.shortSHA,
                published: state.head.date,
                isTest: true,
                versions: versions,
                repo: repo,
                buttonDisabled: disabledReason != nil,
                buttonHelp: disabledReason ?? String(
                    localized: "Build the latest upstream commit into this profile. Your saves and settings stay.", bundle: .module),
                accent: accent,
                accentText: accentText,
                onAccent: onAccent,
                onUpdate: onUpdate
            )
            .frame(maxWidth: 560)
        } else {
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.title2)
                    .foregroundStyle(accentText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Upstream commits available (\(state.head.shortSHA))", bundle: .module)
                        .font(.headline)
                    Text("Enable test builds in Settings › Updates to try the latest upstream commit.", bundle: .module)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 16)
                Button { showsNotes = true } label: { Text("What's New", bundle: .module) }
                    .fixedSize()
            }
            .padding(16)
            .frame(maxWidth: 560)
            .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 12, style: .continuous))
            .accessibilityElement(children: .contain)
            .sheet(isPresented: $showsNotes) {
                WhatsNewSheet(
                    title: String(localized: "What's New in \(engine)", bundle: .module),
                    installedVersion: installedVersion,
                    versions: versions,
                    repo: repo,
                    accentText: accentText
                )
            }
        }
    }
}
