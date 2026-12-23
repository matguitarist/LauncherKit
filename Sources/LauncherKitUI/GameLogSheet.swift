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
    @State private var loadedLog: URL?
    @State private var fileExists = false
    @State private var isLogEmpty = false
    @State private var loadTask: Task<Void, Never>?

    /// `parser` reads the game's lines; `GameLog.Parser()` suits a recomp's "[host +0.083s] …" log.
    public init(log: URL, profileName: String, parser: any LogParser = GameLog.Parser()) {
        self.log = log
        self.profileName = profileName
        self.parser = parser
    }

    #if DEBUG
    /// How many viewers the sheets have made, for tests.
    static var viewersMade = 0
    #endif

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
                if isLogEmpty {
                    ContentUnavailableView {
                        Label { Text("The game left no log.", bundle: .module) } icon: { Image(systemName: "doc.text") }
                    } description: {
                        Text("It stopped before writing anything.", bundle: .module)
                    }
                } else if let viewer {
                    LogViewer(model: viewer, options: options)
                } else {
                    // Never an empty Group: its modifiers (title, toolbar, the task below) would apply to nothing.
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
                    .disabled(!fileExists)
                    .help(String(localized: "Show the log file in Finder", bundle: .module))
                }
            }
        }
        // On the NavigationStack, which is always there, so the probe runs off-main whenever `log` changes.
        .onChange(of: log, initial: true) {
            let target = log
            guard loadedLog != target else { return }
            loadTask?.cancel()
            loadTask = Task {
                await loadLog(target)
            }
        }
        .onDisappear {
            loadTask?.cancel()
        }
        .frame(minWidth: 900, idealWidth: 900, minHeight: 420, idealHeight: 460)
        .onExitCommand { dismiss() }
        .noInitialFocus()
    }

    private func loadLog(_ target: URL) async {
        guard loadedLog != target else { return }
        let probe = await Task.detached(priority: .utility) {
            let attrs = try? FileManager.default.attributesOfItem(atPath: target.path)
            let exists = attrs != nil
            let size = (attrs?[.size] as? Int) ?? 0
            return (exists: exists, isEmpty: size == 0)
        }.value
        guard !Task.isCancelled, log == target else { return }
        loadedLog = target
        fileExists = probe.exists
        isLogEmpty = probe.isEmpty
        if probe.isEmpty {
            viewer = nil
        } else {
            viewer = Self.makeViewer(for: target, parser: parser)
            #if DEBUG
            Self.viewersMade += 1
            #endif
        }
    }

    private var options: LogViewerOptions {
        var options = LogViewerOptions()
        options.emptyTitle = String(localized: "The game left no log.", bundle: .module)
        options.emptyMessage = String(localized: "It stopped before writing anything.", bundle: .module)
        return options
    }

    /// No file, or an empty one.
    nonisolated public static func isEmpty(_ log: URL) -> Bool {
        ((try? FileManager.default.attributesOfItem(atPath: log.path)[.size] as? Int) ?? 0) == 0
    }
}
