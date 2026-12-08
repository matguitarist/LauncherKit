import AppKit
import AppShellKit
import LogKitUI
import SwiftUI

/// The game's own log of one run, in LogKit's viewer: levels, sources, search with ⌘F. A sheet: a short look, then
/// back to Play.
///
///     .sheet(item: $model.logSheet) { GameLogSheet(log: $0.log, profileName: $0.profileName, parser: GameReport.parser) }
public struct GameLogSheet: View {
    @Environment(\.dismiss) private var dismiss
    let log: URL
    let profileName: String
    @State private var viewer: LogViewerModel

    public init(log: URL, profileName: String, parser: any LogParser) {
        self.log = log
        self.profileName = profileName
        _viewer = State(initialValue: LogViewerModel(file: LogFileSource(
            files: [.init(String(localized: "Game Log", bundle: .module), url: log)],
            folder: log.deletingLastPathComponent(),
            parser: parser)))
    }

    public var body: some View {
        NavigationStack {
            Group {
                if Self.isEmpty(log) {
                    ContentUnavailableView {
                        Label { Text("The game left no log.", bundle: .module) } icon: { Image(systemName: "doc.text") }
                    } description: {
                        Text("It stopped before writing anything.", bundle: .module)
                    }
                } else {
                    LogViewer(model: viewer, options: options)
                }
            }
            .navigationTitle(String(localized: "Log — \(profileName)", bundle: .module))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Text("Close", bundle: .module) }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([log])
                    } label: {
                        Label { Text("Show in Finder", bundle: .module) } icon: { Image(systemName: "folder") }
                    }
                    .help(String(localized: "Show the log file in Finder", bundle: .module))
                }
            }
        }
        .frame(minWidth: 900, idealWidth: 900, minHeight: 420, idealHeight: 460)
        .onExitCommand { dismiss() }
        .noInitialFocus()
    }

    private var options: LogViewerOptions {
        var options = LogViewerOptions()
        options.emptyTitle = String(localized: "The game left no log.", bundle: .module)
        options.emptyMessage = String(localized: "It stopped before writing anything.", bundle: .module)
        return options
    }

    /// No file, or an empty one.
    public static func isEmpty(_ log: URL) -> Bool {
        ((try? FileManager.default.attributesOfItem(atPath: log.path)[.size] as? Int) ?? 0) == 0
    }
}
