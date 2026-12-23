import Foundation

/// Local media and manual discovery for a game across ES-DE, EmulationStation (`<root>/<kind>/<name>.<ext>`),
/// and RetroArch thumbnail folders (`Named_Boxarts`, `Named_Snaps`, …). Read in place, never copied.
public struct GameArt: Equatable, Sendable {
    /// Fan art, else a screenshot or title screen: the Play page's backdrop.
    public var backdrop: URL?
    /// The game's logo (wheel, marquee): shown in place of the title.
    public var logo: URL?
    /// Box art, for the sidebar and welcome page.
    public var box: URL?
    /// The manual, a PDF.
    public var manual: URL?

    public init(backdrop: URL? = nil, logo: URL? = nil, box: URL? = nil, manual: URL? = nil) {
        self.backdrop = backdrop
        self.logo = logo
        self.box = box
        self.manual = manual
    }

    public var isEmpty: Bool { backdrop == nil && logo == nil && box == nil && manual == nil }

    /// The folder names each kind goes by, in order of preference.
    public static let backdropFolders = ["fanart", "screenshots", "titlescreens", "Named_Snaps", "Named_Titles"]
    public static let logoFolders = ["logos", "wheel", "marquees", "Named_Logos"]
    public static let boxFolders = ["2dboxes", "covers", "boxart", "box2dfront", "Named_Boxarts", "3dboxes"]
    public static let manualFolders = ["manuals"]
    public static let imageExtensions = ["heic", "webp", "avif", "png", "jpg", "jpeg", "gif", "tiff", "bmp"]

    /// Builds candidate media filenames (without extensions) from ROM filenames or archive members and release names,
    /// adding RetroArch sanitized variants (`&*/:`<>?\|` -> `_`) while preserving order and uniqueness.
    public static func candidateNames(romFiles: [String] = [], releaseNames: [String]) -> [String] {
        var base: [String] = []
        for file in romFiles {
            let stem = (file as NSString).deletingPathExtension
            if !stem.isEmpty { base.append(stem) }
        }
        base += releaseNames
        let retroArch = base.map { String($0.map { "&*/:`<>?\\|".contains($0) ? "_" : $0 }) }
        var seen = Set<String>()
        return (base + retroArch).filter { seen.insert($0).inserted }
    }

    /// Standard ES-DE / EmulationStation / RetroArch media roots for the given system folder slugs
    /// (e.g. `systems: ["snes"]`, `retroArchSystems: ["Nintendo - Super Nintendo Entertainment System"]`).
    public static func standardRoots(
        systems: [String],
        retroArchSystems: [String] = [],
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [URL] {
        var paths: [String] = []
        for prefix in ["Emulation/Media", "ES-DE/downloaded_media", ".emulationstation/downloaded_media"] {
            for system in systems {
                paths.append("\(prefix)/\(system)")
            }
        }
        for system in retroArchSystems {
            paths.append("Library/Application Support/RetroArch/thumbnails/\(system)")
        }
        return paths.map { home.appending(path: $0, directoryHint: .isDirectory) }
    }

    /// Finds art in the first root that holds at least one matching asset, so art from two front-ends is never
    /// mixed. Reads each candidate folder once with `contentsOfDirectory` and uses `Set` lookup.
    public static func find(
        names: [String],
        in roots: [URL],
        imageExtensions: [String] = GameArt.imageExtensions
    ) -> GameArt {
        guard !names.isEmpty else { return GameArt() }
        let fm = FileManager.default
        for root in roots where fm.fileExists(atPath: root.path) {
            let art = GameArt(
                backdrop: first(in: root, folders: backdropFolders, names: names, extensions: imageExtensions),
                logo: first(in: root, folders: logoFolders, names: names, extensions: imageExtensions),
                box: first(in: root, folders: boxFolders, names: names, extensions: imageExtensions),
                manual: first(in: root, folders: manualFolders, names: names, extensions: ["pdf"])
            )
            if !art.isEmpty { return art }
        }
        return GameArt()
    }

    /// Convenience overload combining `candidateNames(romFiles:releaseNames:)` and `find(names:in:imageExtensions:)`.
    public static func find(
        romFiles: [String] = [],
        releaseNames: [String],
        in roots: [URL],
        imageExtensions: [String] = GameArt.imageExtensions
    ) -> GameArt {
        find(names: candidateNames(romFiles: romFiles, releaseNames: releaseNames), in: roots, imageExtensions: imageExtensions)
    }

    /// Returns the first existing file matching `(names x extensions)` across `folders` under `root`,
    /// scanning each folder once with `contentsOfDirectory` and looking up candidates in a `Set`.
    public static func first(in root: URL, folders: [String], names: [String], extensions: [String]) -> URL? {
        let fm = FileManager.default
        for folder in folders {
            let dir = root.appending(path: folder, directoryHint: .isDirectory)
            guard let entries = try? fm.contentsOfDirectory(atPath: dir.path), !entries.isEmpty else { continue }
            let existing = Set(entries)
            let byLower = Dictionary(entries.map { ($0.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
            for name in names {
                for ext in extensions {
                    let filename = "\(name).\(ext)"
                    if existing.contains(filename) {
                        return dir.appending(path: filename)
                    }
                    if let matched = byLower[filename.lowercased()] {
                        return dir.appending(path: matched)
                    }
                }
            }
        }
        return nil
    }
}
