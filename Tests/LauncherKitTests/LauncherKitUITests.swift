import Foundation
import Testing
@testable import LauncherKitUI

@Suite struct LauncherKitUITests {
    /// Every literal the screens show has its French in the kit's catalog.
    @Test func everyStringHasFrench() throws {
        let sources = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "Sources/LauncherKitUI")
        let catalog = try JSONSerialization.jsonObject(with: Data(contentsOf: sources.appending(path: "Resources/Localizable.xcstrings"))) as! [String: Any]
        let strings = catalog["strings"] as! [String: [String: Any]]
        let pattern = try Regex(#"(?:Text|String)\((?:localized: )?"((?:[^"\\]|\\.)*)",\s*bundle: \.module"#)
        var missing: [String] = []
        var seen = 0
        for name in try FileManager.default.contentsOfDirectory(atPath: sources.path) where name.hasSuffix(".swift") {
            let text = try String(contentsOf: sources.appending(path: name), encoding: .utf8)
            for match in text.matches(of: pattern) {
                let key = String(match.output[1].substring!)
                    .replacing(/\\\([^)]*\)/, with: "%@").replacing("\\(", with: "")
                seen += 1
                let fr = (strings[key]?["localizations"] as? [String: Any])?["fr"]
                if fr == nil { missing.append("\(name): \(key)") }
            }
        }
        #expect(seen > 20, "found only \(seen) strings: the pattern no longer matches")
        #expect(missing.isEmpty, "no French for: \(missing)")
    }

    @Test func playTime() {
        #expect(PlayTimeFormat.playTime(30) == "less than a minute")
        #expect(PlayTimeFormat.lastPlayed(nil) == "Never")
    }
}
