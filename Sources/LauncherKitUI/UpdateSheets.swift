import AppShellKit
import LauncherKit
import SwiftUI

/// Modal What's New sheet showing one or more `VersionChanges`, with optional GitHub link and Update action.
public struct WhatsNewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let installedVersion: String?
    let versions: [VersionChanges]
    let repo: UpstreamRepo?
    let accentText: Color
    let onUpdate: (() -> Void)?

    public init(
        title: String,
        installedVersion: String? = nil,
        versions: [VersionChanges],
        repo: UpstreamRepo? = nil,
        accentText: Color = .accentColor,
        onUpdate: (() -> Void)? = nil
    ) {
        self.title = title
        self.installedVersion = installedVersion
        self.versions = versions
        self.repo = repo
        self.accentText = accentText
        self.onUpdate = onUpdate
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.title2.bold())
                if let installedVersion {
                    Text("You have \(installedVersion).", bundle: .module)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if versions.isEmpty {
                        Text("No changes listed.", bundle: .module)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(versions) { version in
                        VersionChangelogSection(version: version, repo: repo, accentText: accentText)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
            }
            .modifier(FitsScrollContent(maxHeight: 420))
            Divider()
            HStack {
                if let page = versions.first?.page ?? repo?.page {
                    Link(destination: page) {
                        Text("View on GitHub", bundle: .module)
                    }
                }
                Spacer()
                if let onUpdate {
                    Button { dismiss() } label: { Text("Later", bundle: .module) }
                        .keyboardShortcut(.cancelAction)
                    Button {
                        dismiss()
                        onUpdate()
                    } label: { Text("Update Now", bundle: .module) }
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button { dismiss() } label: { Text("Done", bundle: .module) }
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(20)
        }
        .frame(width: 560)
        .noInitialFocus()
    }
}

private struct FitsScrollContent: ViewModifier {
    let maxHeight: CGFloat

    func body(content: Content) -> some View {
        if #available(macOS 15, *) {
            content.fitsContent(max: maxHeight)
        } else {
            content.frame(maxHeight: maxHeight)
        }
    }
}
