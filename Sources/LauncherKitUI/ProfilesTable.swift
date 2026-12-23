import SwiftUI

/// Every profile with its version and play stats. Click selects it, double-click plays it, and the context menu
/// holds the app's own profile actions. The app keeps its @Query and passes the profiles in.
///
///     ProfilesTable(profiles, current: model.currentProfile?.uuid, message: $model.profileMessage,
///                   versionTitle: "Egg of Time", emptyMessage: String(localized: "Install Egg of Time from the Play page."),
///                   select: { model.selection = $0.uuid }, play: { model.selection = $0.uuid; model.sidebar = .play }) {
///         ProfileActions(profile: $0)
///     }
public struct ProfilesTable<Profile: LauncherProfile, Actions: View>: View {
    /// A column between Name and Version, for a launcher with several games.
    public struct Column {
        public var title: String
        public var value: (Profile) -> String
        public init(_ title: String, value: @escaping (Profile) -> String) {
            self.title = title
            self.value = value
        }
    }

    let profiles: [Profile]
    let current: UUID?
    @Binding var message: ProfileMessage?
    let versionTitle: String
    let extra: Column?
    let emptySymbol: String
    let emptyMessage: String
    let select: (Profile) -> Void
    let play: (Profile) -> Void
    let actions: (Profile) -> Actions
    @State private var selected: Profile.ID?

    public init(_ profiles: [Profile], current: UUID?, message: Binding<ProfileMessage?>,
                versionTitle: String? = nil, extra: Column? = nil,
                emptySymbol: String = "person.2", emptyMessage: String? = nil,
                select: @escaping (Profile) -> Void, play: @escaping (Profile) -> Void,
                @ViewBuilder actions: @escaping (Profile) -> Actions) {
        self.profiles = profiles
        self.current = current
        _message = message
        self.versionTitle = versionTitle ?? String(localized: "Version", bundle: .module)
        self.extra = extra
        self.emptySymbol = emptySymbol
        self.emptyMessage = emptyMessage ?? String(localized: "Install the game from the Play page.", bundle: .module)
        self.select = select
        self.play = play
        self.actions = actions
    }

    public var body: some View {
        table
            .contextMenu(forSelectionType: Profile.ID.self) { ids in
                if let profile = profiles.first(where: { ids.contains($0.id) }) { actions(profile) }
            } primaryAction: { ids in
                if let profile = profiles.first(where: { ids.contains($0.id) }) { play(profile) }
            }
            .onChange(of: selected) { _, id in
                if let profile = profiles.first(where: { $0.id == id }) { select(profile) }
            }
            // The Play page's profile, when the table appears and whenever current or profiles updates.
            .onChange(of: SelectionKey(current: current, ids: profiles.map(\.uuid)), initial: true) {
                selected = Self.selection(current: current, in: profiles)
            }
            .overlay {
                if profiles.isEmpty {
                    ContentUnavailableView {
                        Label { Text("No Profiles", bundle: .module) } icon: { Image(systemName: emptySymbol) }
                    } description: {
                        Text(emptyMessage)
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { ProfileNotice(message: $message) }
            .navigationTitle(Text("Profiles", bundle: .module))
    }

    // Two tables, since a column builder can't hold an optional column before macOS 14.4.
    @ViewBuilder private var table: some View {
        if let extra {
            Table(profiles, selection: $selected) {
                TableColumn(Text("Name", bundle: .module)) { nameCell($0) }
                    .width(min: 120, ideal: 210)
                TableColumn(extra.title) { Text(extra.value($0)) }
                    .width(min: 96, ideal: 150)
                TableColumn(versionTitle) { Text(verbatim: $0.gameVersion) }
                    .width(min: 56, ideal: 80)
                TableColumn(Text("Last Played", bundle: .module)) { Text(PlayTimeFormat.lastPlayed($0.lastPlayedAt)) }
                    .width(min: 88, ideal: 140)
                TableColumn(Text("Play Time", bundle: .module)) { playTimeCell($0) }
                    .width(min: 72, ideal: 96)
            }
        } else {
            Table(profiles, selection: $selected) {
                TableColumn(Text("Name", bundle: .module)) { nameCell($0) }
                    .width(min: 140, ideal: 240)
                TableColumn(versionTitle) { Text(verbatim: $0.gameVersion) }
                    .width(min: 56, ideal: 128)
                TableColumn(Text("Last Played", bundle: .module)) { Text(PlayTimeFormat.lastPlayed($0.lastPlayedAt)) }
                    .width(min: 96, ideal: 160)
                TableColumn(Text("Play Time", bundle: .module)) { playTimeCell($0) }
                    .width(min: 72, ideal: 108)
            }
        }
    }

    /// The row to select for the Play page's profile, nil when it isn't in the table.
    static func selection(current: UUID?, in profiles: [Profile]) -> Profile.ID? {
        profiles.first { $0.uuid == current }?.id
    }

    private struct SelectionKey: Equatable {
        var current: UUID?
        var ids: [UUID]
    }

    private func nameCell(_ profile: Profile) -> some View {
        let isCurrent = profile.uuid == current
        return Text(profile.name)
            .fontWeight(isCurrent ? .semibold : .regular)
            .help(isCurrent ? String(localized: "On the Play page", bundle: .module) : "")
    }

    private func playTimeCell(_ profile: Profile) -> Text {
        Text(profile.playTime > 0 ? PlayTimeFormat.playTime(profile.playTime) : "—")
    }
}
