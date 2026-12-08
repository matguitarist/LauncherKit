@_exported import LauncherKit
import AppShellKit
import Foundation

/// What the shared screens read from a launcher's profile. A SwiftData `Profile` model already has all of it.
public protocol LauncherProfile: AnyObject, Identifiable {
    /// Stable across launches: folders and the app's selection use it.
    var uuid: UUID { get }
    var name: String { get }
    /// The game or port version installed in this profile ("0.4.6").
    var gameVersion: String { get }
    var lastPlayedAt: Date? { get }
    /// Total play time in seconds.
    var playTime: Double { get }
}

/// How play stats read in the Profiles table, in the app's language.
public enum PlayTimeFormat {
    /// "2 hours ago", or "Never".
    public static func lastPlayed(_ date: Date?) -> String {
        date.map { $0.formatted(.relative(presentation: .named).locale(.app)) }
            ?? String(localized: "Never", bundle: .module)
    }

    /// "2 hr, 14 min", or "less than a minute".
    public static func playTime(_ seconds: Double) -> String {
        seconds < 60 ? String(localized: "less than a minute", bundle: .module)
            : Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated).locale(.app))
    }
}
