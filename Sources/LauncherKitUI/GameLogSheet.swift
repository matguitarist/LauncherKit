import AppKit
import AppShellKit
import LauncherKit
import LogKitUI
import SwiftUI

/// The game's own log of one run, in LogKit's viewer: levels, sources, search with ⌘F. A sheet: a short look, then
/// back to Play.
///
///     .sheet(item: $model.logSheet) { GameLogSheet(log: $0.log, profileName: $0.profileName) }
public struct GameLogSheet: View {
    @Environment(\.dismiss) private var dismiss
    let log: URL
    let profileName: String
    let parser: any LogParser
    /// Made once for each log, not each time SwiftUI makes the view again, so the viewer keeps its filters.
    @State private var viewer: LogViewerModel?

    /// `parser` reads the game's lines; `GameLog.Parser()` suits a recomp's "[host +0.083s] …" log.
    public init(log: URL, profileName: String, parser: any LogParser = GameLog.Parser()) {
        self.log = log
        self.profileName = profileName
        self.parser = parser
    }

    /// How many viewers the sheets have made, for tests.
    static var viewersMade = 0

    /// The viewer for one log file.
    static func makeViewer(for log: URL, parser: any LogParser) -> LogViewerModel {
        LogViewerModel(file: LogFileSource(
            files: [.init(String(localized: "Game Log", bundle: .module), url: log)],
            folder: log.deletingLastPathComponent(),
            parser: parser))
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
                } else if let viewer {
                    LogViewer(model: viewer, options: options)
                } else {
                    // Never an empty Group: its modifiers (title, toolbar, the onChange below) would apply to nothing.
                    Color.clear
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
        // On the NavigationStack, which is always there, so the viewer is made whatever the Group shows.
        .onChange(of: log, initial: true) {
            viewer = Self.makeViewer(for: log, parser: parser)
            Self.viewersMade += 1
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
