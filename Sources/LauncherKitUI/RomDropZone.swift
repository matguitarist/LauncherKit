import SwiftUI

/// What a check of the player's ROM found, each with its own symbol and color: green, the supported copy; yellow,
/// the right game in a copy that fails the check; red, another game or file.
public enum RomVerdict: Sendable {
    case match, wrongCopy, wrongGame

    public var symbol: String {
        switch self {
        case .match: "checkmark.circle.fill"
        case .wrongCopy: "exclamationmark.triangle.fill"
        case .wrongGame: "xmark.octagon.fill"
        }
    }

    public var color: Color {
        switch self {
        case .match: .green
        case .wrongCopy: .yellow
        case .wrongGame: .red
        }
    }
}

/// The dashed card the player drops a ROM on, or clicks to choose one. It shows the check's verdict, its words, and
/// the file's name. The launcher says what is checked and how; this only shows it.
public struct RomDropZone: View {
    let verdict: RomVerdict?
    let isChecking: Bool
    let title: String
    let detail: String?
    let detailHelp: String?
    let accessibilityLabel: String
    let accent: Color
    let cornerRadius: CGFloat
    let padding: CGFloat
    let choose: () -> Void
    let drop: (URL) -> Void
    let decorate: (AnyView) -> AnyView
    @State private var dropTargeted = false

    /// `decorate` wraps the card's content, for an app's layout probes.
    public init(verdict: RomVerdict?, isChecking: Bool, title: String, detail: String?, detailHelp: String? = nil,
                accessibilityLabel: String? = nil, accent: Color = .accentColor, cornerRadius: CGFloat = 16,
                padding: CGFloat = 24, choose: @escaping () -> Void, drop: @escaping (URL) -> Void,
                decorate: @escaping (AnyView) -> AnyView = { $0 }) {
        self.verdict = verdict
        self.isChecking = isChecking
        self.title = title
        self.detail = detail
        self.detailHelp = detailHelp
        self.accessibilityLabel = accessibilityLabel ?? String(localized: "Choose your ROM", bundle: .module)
        self.accent = accent
        self.cornerRadius = cornerRadius
        self.padding = padding
        self.choose = choose
        self.drop = drop
        self.decorate = decorate
    }

    public var body: some View {
        Button { if !isChecking { choose() } } label: {
            decorate(AnyView(content.frame(maxWidth: .infinity, maxHeight: .infinity)))
                .padding(padding)
                .frame(width: 440, height: 216)
                .background(.quaternary.opacity(dropTargeted ? 0.6 : 0.25), in: .rect(cornerRadius: cornerRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(dropTargeted ? accent : borderColor, style: StrokeStyle(lineWidth: 2, dash: [8, 4]))
                }
                .contentShape(.rect(cornerRadius: cornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(title)
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first, !isChecking else { return false }
            drop(url)
            return true
        } isTargeted: { dropTargeted = $0 }
    }

    private var content: some View {
        VStack(spacing: 12) {
            Group {
                if isChecking {
                    ProgressView().controlSize(.large)
                } else {
                    Image(systemName: verdict?.symbol ?? "arrow.down.doc")
                        .font(.system(size: 40))
                        .foregroundStyle(verdict.map { AnyShapeStyle($0.color) } ?? AnyShapeStyle(.secondary))
                }
            }
            .frame(height: 48)
            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(detailHelp ?? detail)
            }
        }
    }

    private var borderColor: Color {
        verdict?.color.opacity(0.7) ?? Color.secondary.opacity(0.4)
    }
}

/// A launcher's first page: a title, what the launcher does, the drop zone, and the launcher's own buttons under it.
/// `announcement` is read by VoiceOver whenever it changes, as the drop zone's title does after a check.
public struct LauncherWelcome<Zone: View, Footer: View>: View {
    let title: String
    let subtitle: String
    let subtitleWidth: CGFloat
    let announcement: String
    let back: (() -> Void)?
    let zone: Zone
    let footer: Footer

    /// `back`, when given, shows Back to Play (Escape) under the footer.
    public init(title: String, subtitle: String, subtitleWidth: CGFloat = 440, announcement: String,
                back: (() -> Void)? = nil, @ViewBuilder zone: () -> Zone, @ViewBuilder footer: () -> Footer) {
        self.title = title
        self.subtitle = subtitle
        self.subtitleWidth = subtitleWidth
        self.announcement = announcement
        self.back = back
        self.zone = zone()
        self.footer = footer()
    }

    public var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Text(title)
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)
                Text(subtitle)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: subtitleWidth)
            }
            zone
            footer
            if let back {
                Button { back() } label: { Text("Back to Play", bundle: .module) }
                    .buttonStyle(.borderless)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: announcement) {
            AccessibilityNotification.Announcement(announcement).post()
        }
    }
}
