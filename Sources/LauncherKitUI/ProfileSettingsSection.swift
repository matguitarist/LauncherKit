import SwiftUI

/// The first section of every Settings tab that changes one profile's game settings: which profile, as a picker
/// that also switches the Play page's profile, and a footer that says to quit the game while it runs (the game
/// rewrites its own files when it quits, so the tab locks). A launcher with several games names the game in
/// `title`, and its `select` switches the game too. Shows nothing when there is no profile yet; the launcher shows
/// its own empty state.
///
///     ProfileSettingsSection(profiles: profiles, current: model.currentProfile, isPlaying: model.isPlaying) {
///         model.selection = $0.uuid
///     }
public struct ProfileSettingsSection<Profile: LauncherProfile>: View {
    private let profiles: [Profile]
    private let current: Profile?
    private let isPlaying: Bool
    private let title: (Profile) -> String
    private let note: Text?
    private let select: (Profile) -> Void

    /// - Parameters:
    ///   - note: the footer while the game isn't running, such as where the settings are saved.
    public init(profiles: [Profile], current: Profile?, isPlaying: Bool,
                title: @escaping (Profile) -> String = { $0.name }, note: Text? = nil,
                select: @escaping (Profile) -> Void) {
        self.profiles = profiles
        self.current = current
        self.isPlaying = isPlaying
        self.title = title
        self.note = note
        self.select = select
    }

    public var body: some View {
        if let current {
            Section {
                Picker(selection: selection(current)) {
                    ForEach(Self.choices(profiles, current: current), id: \.uuid) { profile in
                        Text(verbatim: title(profile)).tag(profile.uuid)
                    }
                } label: {
                    Text("Profile", bundle: .module)
                }
                // Switching profiles mid-game would edit one the game isn't using; the launcher locks the rest.
                .disabled(isPlaying)
            } footer: {
                if isPlaying {
                    Text("Quit the game to change these settings.", bundle: .module)
                } else if let note {
                    note
                }
            }
        }
    }

    private func selection(_ current: Profile) -> Binding<UUID> {
        Binding { current.uuid } set: { id in
            if let picked = profiles.first(where: { $0.uuid == id }), picked.uuid != current.uuid { select(picked) }
        }
    }

    /// The profiles to list: all of them, and the current one even when the list doesn't have it yet.
    static func choices(_ profiles: [Profile], current: Profile) -> [Profile] {
        profiles.contains { $0.uuid == current.uuid } ? profiles : [current] + profiles
    }
}

/// Why the last change to a tab's settings couldn't be saved, under its sections. Nothing when it saved.
public struct SettingsErrorSection: View {
    private let message: String?

    public init(_ message: String?) {
        self.message = message
    }

    public var body: some View {
        if let message {
            Section {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .symbolRenderingMode(.multicolor)
            }
        }
    }
}
