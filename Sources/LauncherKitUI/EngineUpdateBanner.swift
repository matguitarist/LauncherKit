import LauncherKit
import SwiftUI

/// "MegaManXSNESRecomp v2.4.19 is available" on the Play page, with What's New and Update. The launcher says when
/// Update is off and why; What's New opens the notes of every release since the profile's.
public struct EngineUpdateBanner: View {
    @State private var showsNotes = false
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
    ///   - disabledReason: Why Update can't be pressed now ("Quit the game to update"), or nil when it can.
    public init(
        engine: String,
        version: String,
        isTested: Bool,
        installedVersion: String? = nil,
        versions: [VersionChanges] = [],
        repo: UpstreamRepo? = nil,
        disabledReason: String? = nil,
        accentText: Color = .accentColor,
        onUpdate: @escaping () -> Void
    ) {
        self.engine = engine
        self.version = version
        self.isTested = isTested
        self.installedVersion = installedVersion
        self.versions = versions
        self.repo = repo
        self.disabledReason = disabledReason
        self.accentText = accentText
        self.onUpdate = onUpdate
    }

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
                    if isTested {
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
                Button { showsNotes = true } label: { Text("What's New", bundle: .module) }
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
        .sheet(isPresented: $showsNotes) {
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
