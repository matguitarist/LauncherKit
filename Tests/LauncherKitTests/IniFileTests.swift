import Foundation
import Testing
@testable import LauncherKit

struct IniFileTests {
    static let game = "# the game's own\r\n[Graphics]\r\nFullscreen = 0\r\n; Shader = x\r\nVSync = 1\r\nfullscreen = 1\r\n\r\n[Sound]\r\nVolume = 80\r\n"

    @Test func readsTheLastLineOfAKeyWithoutCase() {
        let ini = IniFile(text: Self.game)
        #expect(ini.value("FULLSCREEN", in: "graphics") == "1")
        #expect(ini.value("Shader", in: "Graphics") == nil, "a comment holds no key")
        #expect(ini.value("Volume", in: "Graphics") == nil)
        #expect(ini.entries(in: "Graphics").map(\.key) == ["Fullscreen", "VSync", "fullscreen"])
    }

    @Test func anEditKeepsEveryOtherLineAndTheLineEndings() {
        var ini = IniFile(text: Self.game)
        ini.set("Fullscreen", to: "0", in: "Graphics")
        ini.set("Renderer", to: "auto", in: "Graphics")
        ini.set("Rumble", to: "1", in: "Input")
        #expect(ini.text == "# the game's own\r\n[Graphics]\r\nFullscreen = 0\r\n; Shader = x\r\nVSync = 1\r\nFullscreen = 0\r\nRenderer = auto\r\n\r\n[Sound]\r\nVolume = 80\r\n\r\n[Input]\r\nRumble = 1\r\n")
    }

    @Test func theLauncherWritesItsOwnSeparatorAndWidth() {
        var video = IniFile(text: "", separator: "=")
        video.set("Aspect", to: "16:9", in: "Video")
        #expect(video.text == "[Video]\nAspect=16:9\n")
        var keys = IniFile(text: "[player1]\n", keyWidth: 6)
        keys.set("a", to: "X", in: "player1")
        #expect(keys.text == "[player1]\na      = X\n")
    }

    @Test func aFileIsWrittenOnlyWhenItChanged() throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "config.ini")
        #expect(IniFile.read(url, fallback: "[A]\nk = v\n").value("k", in: "A") == "v")
        var ini = IniFile.read(url)
        ini.set("k", to: "v", in: "A")
        try ini.write(to: url, unlessSameAs: nil)
        #expect(read(url) == "[A]\nk = v\n")
        let old = Date(timeIntervalSince1970: 0)
        try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: url.path)
        let same = IniFile.read(url)
        try same.write(to: url, unlessSameAs: same.text)
        #expect((try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date) == old)
        #expect(IniFile.read(url, separator: "=").value("k", in: "a") == "v")
    }
}
