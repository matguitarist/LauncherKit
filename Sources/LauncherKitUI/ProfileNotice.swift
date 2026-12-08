import AppKit
import SwiftUI

/// What the last profile action did, shown under the Profiles table.
public enum ProfileMessage: Equatable, Sendable {
    /// Deleted with Keep Saves: the saves and settings are in `folder`.
    case kept(name: String, folder: URL)
    case failed(String)
}

/// The bar under the Profiles table that says where kept saves went, or why an action failed.
public struct ProfileNotice: View {
    @Binding var message: ProfileMessage?

    public init(message: Binding<ProfileMessage?>) {
        _message = message
    }

    public var body: some View {
        switch message {
        case .kept(let name, let folder):
            bar {
                Label { Text("The saves of \(name) are in Kept Saves, with its settings.", bundle: .module) } icon: {
                    Image(systemName: "tray.full")
                }
                Spacer(minLength: 16)
                Button { NSWorkspace.shared.activateFileViewerSelecting([folder]) } label: {
                    Text("Show in Finder", bundle: .module)
                }
            }
        case .failed(let text):
            bar {
                Label(text, systemImage: "exclamationmark.triangle.fill")
                    .symbolRenderingMode(.multicolor)
                Spacer(minLength: 16)
            }
        case nil:
            EmptyView()
        }
    }

    private func bar(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(spacing: 12) {
            content()
            Button { message = nil } label: { Text("Done", bundle: .module) }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.bar)
    }
}
