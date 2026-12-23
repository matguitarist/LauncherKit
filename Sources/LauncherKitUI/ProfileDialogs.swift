import SwiftUI

public extension View {
    /// Rename and Delete ask here, so the menu bar and the Profiles page share them. Set `rename` or `delete` to a
    /// profile to ask; `onDelete`'s Bool is Keep Saves, the default answer. `onRename` gets the name cleaned with
    /// `ProfileName.clean`: trimmed, and the old name when the field was left empty.
    func profileDialogs<Profile: LauncherProfile>(rename: Binding<Profile?>, delete: Binding<Profile?>,
                                                  deleteMessage: String? = nil,
                                                  onRename: @escaping (Profile, String) -> Void,
                                                  onDelete: @escaping (Profile, _ keepSaves: Bool) -> Void) -> some View {
        modifier(ProfileDialogs(rename: rename, delete: delete,
                                deleteMessage: deleteMessage ?? String(localized: "The game files are removed. Kept saves go to Kept Saves in the data folder with the profile's settings, so you can bring them back later.", bundle: .module),
                                onRename: onRename, onDelete: onDelete))
    }
}

struct ProfileDialogs<Profile: LauncherProfile>: ViewModifier {
    @Binding var rename: Profile?
    @Binding var delete: Profile?
    let deleteMessage: String
    let onRename: (Profile, String) -> Void
    let onDelete: (Profile, Bool) -> Void
    @State private var newName = ""

    /// The typed name, trimmed with runs of spaces collapsed; the profile's own name when nothing is left.
    static func cleanName(_ typed: String, for profile: Profile) -> String {
        ProfileName.clean(typed, fallback: profile.name)
    }

    func body(content: Content) -> some View {
        content
            .alert(
                Text("Rename Profile", bundle: .module),
                isPresented: Binding(get: { rename != nil }, set: { if !$0 { rename = nil } }),
                presenting: rename
            ) { profile in
                TextField(text: $newName) { Text("Name", bundle: .module) }
                Button {
                    onRename(profile, Self.cleanName(newName, for: profile))
                } label: { Text("Rename", bundle: .module) }
                    .keyboardShortcut(.defaultAction)
                Button(role: .cancel) {} label: { Text("Cancel", bundle: .module) }
            }
            .onChange(of: rename?.uuid) { newName = rename?.name ?? "" }
            .confirmationDialog(
                delete.map { String(localized: "Delete \($0.name)?", bundle: .module) } ?? "",
                isPresented: Binding(get: { delete != nil }, set: { if !$0 { delete = nil } }),
                presenting: delete
            ) { profile in
                Button {
                    onDelete(profile, true)
                } label: { Text("Delete, Keep Saves", bundle: .module) }
                    .keyboardShortcut(.defaultAction)
                Button(role: .destructive) {
                    onDelete(profile, false)
                } label: {
                    Text("Delete Profile and Saves", bundle: .module)
                }
                Button(role: .cancel) {} label: { Text("Cancel", bundle: .module) }
            } message: { _ in
                Text(deleteMessage)
            }
    }
}
