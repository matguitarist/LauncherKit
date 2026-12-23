@testable import LauncherKit
import Foundation
import Testing

@Suite struct GameArtTests {
    @Test func discoversMediaFoldersInPreferenceOrderWithoutMixingRoots() throws {
        let root1 = try makeFolder()
        let root2 = try makeFolder()
        defer {
            try? FileManager.default.removeItem(at: root1)
            try? FileManager.default.removeItem(at: root2)
        }

        try put("fan", at: root1.appending(path: "fanart/Super Metroid (USA).heic"))
        try put("shot", at: root1.appending(path: "screenshots/Super Metroid (USA).png"))
        try put("wheel", at: root1.appending(path: "wheel/Super Metroid.png"))
        try put("box", at: root1.appending(path: "2dboxes/Super Metroid (USA).jpg"))
        try put("manual", at: root1.appending(path: "manuals/Super Metroid.pdf"))
        // root2 has a logo, but root1 already matched so root2 must not be mixed in.
        try put("logo2", at: root2.appending(path: "logos/Super Metroid.png"))

        let missing = root1.appending(path: "missing")
        let empty = try makeFolder()
        defer { try? FileManager.default.removeItem(at: empty) }

        let art = GameArt.find(
            romFiles: ["Super Metroid (USA).zip"],
            releaseNames: ["Super Metroid"],
            in: [missing, empty, root1, root2]
        )

        #expect(art.backdrop?.lastPathComponent == "Super Metroid (USA).heic")
        #expect(art.backdrop?.pathComponents.contains("fanart") == true)
        #expect(art.logo?.lastPathComponent == "Super Metroid.png")
        #expect(art.logo?.pathComponents.contains("wheel") == true)
        #expect(art.box?.lastPathComponent == "Super Metroid (USA).jpg")
        #expect(art.manual?.lastPathComponent == "Super Metroid.pdf")
        #expect(!art.isEmpty)
        #expect(GameArt.find(releaseNames: ["Super Metroid"], in: [missing, empty]).isEmpty)
    }

    @Test func candidateNamesIncludeRetroArchSanitizedVariants() {
        let names = GameArt.candidateNames(
            romFiles: ["A: B.gba"],
            releaseNames: ["Game: Edition?"]
        )
        #expect(names.contains("A_ B"))
        #expect(names.contains("Game: Edition?"))
        #expect(names.contains("Game_ Edition_"))
    }

    @Test func matchesUppercaseExtensions() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        try put("jpg", at: root.appending(path: "screenshots/Game.JPG"))
        try put("pdf", at: root.appending(path: "manuals/Game.PDF"))
        let art = GameArt.find(releaseNames: ["Game"], in: [root])
        #expect(art.backdrop?.lastPathComponent == "Game.JPG")
        #expect(art.manual?.lastPathComponent == "Game.PDF")
    }

    @Test func standardRootsIncludeFrontendAndRetroArchFolders() {
        let home = URL(filePath: "/Users/player")
        let roots = GameArt.standardRoots(
            systems: ["snes"],
            retroArchSystems: ["Nintendo - Super Nintendo Entertainment System"],
            home: home
        )
        #expect(roots.map(\.path) == [
            "/Users/player/Emulation/Media/snes",
            "/Users/player/ES-DE/downloaded_media/snes",
            "/Users/player/.emulationstation/downloaded_media/snes",
            "/Users/player/Library/Application Support/RetroArch/thumbnails/Nintendo - Super Nintendo Entertainment System",
        ])
    }
}
