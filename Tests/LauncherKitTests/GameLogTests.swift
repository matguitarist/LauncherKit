import Foundation
import LogKit
import Testing
@testable import LauncherKit

struct GameLogTests {
    @Test func theGamesLinesAreRead() {
        let host = GameLog.parseLine("[host +0.083s] renderer initialized: sdl")
        #expect(host == ParsedLine(time: "00:00:00", level: .info, source: "host", message: "renderer initialized: sdl"))
        #expect(GameLog.parseLine("[host  +1.5s] spaced") == ParsedLine(time: "00:00:01", level: .info, source: "host", message: "spaced"))
        #expect(GameLog.parseLine("[host   +812.410s] fatal: x")?.time == "00:13:32")
        #expect(GameLog.parseLine("[host +812.410s] fatal: x")?.time == "00:13:32")
        #expect(GameLog.parseLine("[mods] intro skip: 1/1 hooks")?.source == "mods")
        #expect(GameLog.parseLine("[a b] two words")?.source == "a b")
        #expect(GameLog.parseLine("[Launcher] ROM unreadable: '/x.sfc'")?.level == .error)
        #expect(GameLog.parseLine("[Launcher] Warning: continuing anyway")?.level == .warning)
        #expect(GameLog.parseLine("SM renderer: native=0")?.source == "")
        #expect(GameLog.parseLine("   ") == nil)
    }

    @Test func linesWithoutATimeTakeTheLastOne() {
        let document = GameLog.Parser().parse("[sm] session\n[host +61.5s] a\n[mods] b\n\n")
        #expect(document.entries.map(\.time) == ["00:00:00", "00:01:01", "00:01:01"])
    }

    @Test func aTimeThatIsntOneIsLeftOut() {
        for tag in ["+infs", "+nans", "+1e300s", "+-5s", "+1e9s"] {
            let line = GameLog.parseLine("[host \(tag)] renderer initialized")
            #expect(line?.time == nil, "\(tag)")
            #expect(line?.message == "renderer initialized")
        }
        #expect(GameLog.parseLine("[host +999999999.5s] x")?.time == "277777:46:39")
        #expect(GameLog.elapsed(.infinity) == "00:00:00" && GameLog.elapsed(-1) == "00:00:00")
    }

    @Test func aGameBringsItsOwnWords() {
        let parser = GameLog.Parser(errorWords: ["blocked"], warningWords: ["interp"])
        #expect(parser.parse("[x] write blocked\n[y] interp off\n[z] error").entries.map(\.level) == [.error, .warning, .info])
    }
}
