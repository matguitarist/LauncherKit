import AppKit
import AppShellKit
import SwiftUI

/// The save backups of one profile: back up now, restore one (asks first), restore from a zip, show or trash one.
/// The launcher does the work (`backUp`, `restore`) and reports through `message` and `error`; the list reloads
/// after each, and whenever `isBusy` turns false. `extraButtons` go after Restore from File…, such as Import Save.
public struct SaveBackupsSheet<Extra: View>: View {
    @Environment(\.dismiss) private var dismiss
    let profileName: String
    let folder: URL
    let layout: SaveLayout
    let isPlaying: Bool
    let isBusy: Bool
    let message: String?
    let error: String?
    let emptyMessage: String
    let backUp: () async -> Void
    let restore: (URL) async -> Void
    let extraButtons: Extra
    @State private var backups: [SaveBackup.Backup] = []
    @State private var selection: URL?
    @State private var confirmRestore: URL?
    @State private var choosingFile = false
    @State private var localError: String?

    public init(profileName: String, folder: URL, layout: SaveLayout, isPlaying: Bool, isBusy: Bool,
                message: String?, error: String?, emptyMessage: String? = nil,
                backUp: @escaping () async -> Void, restore: @escaping (URL) async -> Void,
                @ViewBuilder extraButtons: () -> Extra = { EmptyView() }) {
        self.profileName = profileName
        self.folder = folder
        self.layout = layout
        self.isPlaying = isPlaying
        self.isBusy = isBusy
        self.message = message
        self.error = error
        self.emptyMessage = emptyMessage ?? String(localized: "Back up this profile's saves to keep a copy you can restore. Updates make one first, too.", bundle: .module)
        self.backUp = backUp
        self.restore = restore
        self.extraButtons = extraButtons()
    }

    public var body: some View {
        VStack(spacing: 0) {
            Text("Saves of \(profileName)", bundle: .module)
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .accessibilityAddTraits(.isHeader)
            Divider()
            List(backups, selection: $selection) { backup in
                HStack(spacing: 12) {
                    Label(backup.name, systemImage: "doc.zipper")
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 16)
                    Text(backup.size.formatted(.byteCount(style: .file).locale(.app)))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                .tag(backup.url)
                .contextMenu {
                    Button { confirmRestore = backup.url } label: { Text("Restore…", bundle: .module) }
                        .disabled(isPlaying)
                    Button { NSWorkspace.shared.activateFileViewerSelecting([backup.url]) } label: { Text("Show in Finder", bundle: .module) }
                    Divider()
                    Button {
                        localError = nil
                        do {
                            try FileManager.default.trashItem(at: backup.url, resultingItemURL: nil)
                        } catch {
                            localError = error.localizedDescription
                        }
                        Task { await reload() }
                    } label: { Text("Move to Trash", bundle: .module) }
                }
            }
            .overlay {
                if backups.isEmpty {
                    ContentUnavailableView {
                        Label { Text("No Backups", bundle: .module) } icon: { Image(systemName: "archivebox") }
                    } description: {
                        Text(emptyMessage)
                    }
                }
            }
            .frame(minWidth: 560, maxWidth: .infinity, minHeight: 280, maxHeight: 280)
            let activeError = error ?? localError
            if let text = activeError ?? message {
                Divider()
                Label(text, systemImage: activeError == nil ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .symbolRenderingMode(.multicolor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
            }
            Divider()
            HStack(spacing: 12) {
                Button {
                    localError = nil
                    Task { await backUp(); await reload() }
                } label: { Text("Back Up Now", bundle: .module) }
                    .help(String(localized: "Zip this profile's saves (⌘B)", bundle: .module))
                Button { choosingFile = true } label: { Text("Restore from File…", bundle: .module) }
                    .help(String(localized: "Restore saves from a zip, such as a backup from another Mac", bundle: .module))
                    .disabled(isPlaying)
                extraButtons
                Button { NSWorkspace.shared.activateFileViewerSelecting([folder]) } label: { Text("Show in Finder", bundle: .module) }
                    .disabled(backups.isEmpty)
                Spacer()
                if isBusy { ProgressView().controlSize(.small) }
                Button { confirmRestore = selection } label: { Text("Restore…", bundle: .module) }
                    .disabled(selection == nil || isPlaying)
                    .help(isPlaying ? String(localized: "Quit the game to restore saves", bundle: .module)
                                    : String(localized: "Replace this profile's saves with the selected backup", bundle: .module))
                Button { dismiss() } label: { Text("Done", bundle: .module) }
                    .keyboardShortcut(.defaultAction)
            }
            .disabled(isBusy)
            .padding(16)
            .fixedSize(horizontal: true, vertical: false)
        }
        .confirmationDialog(
            Text("Restore these saves?", bundle: .module),
            isPresented: Binding(get: { confirmRestore != nil }, set: { if !$0 { confirmRestore = nil } }),
            presenting: confirmRestore
        ) { zip in
            Button {
                localError = nil
                Task {
                    let accessed = zip.startAccessingSecurityScopedResource()
                    defer { if accessed { zip.stopAccessingSecurityScopedResource() } }
                    await restore(zip)
                    await reload()
                }
            } label: { Text("Restore", bundle: .module) }
            .keyboardShortcut(.defaultAction)
            Button(role: .cancel) {} label: { Text("Cancel", bundle: .module) }
        } message: { _ in
            Text("The current saves of \(profileName) are replaced. They're backed up first, so you can go back.", bundle: .module)
        }
        .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.zip]) { result in
            if case .success(let url) = result { confirmRestore = url }
        }
        .onExitCommand { dismiss() }
        .task { await reload() }
        .onChange(of: isBusy) { if !isBusy { Task { await reload() } } }
        .noInitialFocus()
    }

    private func reload() async {
        let layout = self.layout
        let folder = self.folder
        let loaded = await Task.detached(priority: .utility) {
            SaveBackup(layout).list(in: folder)
        }.value
        backups = loaded
        if let selection, !loaded.contains(where: { $0.url == selection }) { self.selection = nil }
    }
}
