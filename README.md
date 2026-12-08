# LauncherKit

> [Version française](README.fr.md)

What every game launcher of mine shares, whatever the engine. It gathers the copies in AM2R, SM, Chrono, Nocturne and
zOracle Launcher Plus and in GBALauncherKit, which differed only in where each game keeps its saves.

- **SaveLayout**: where one game keeps its saves (`saves/`, `rom/`, `user/`), which files are saves (the whole
  folder, or only `.srm`, `.sav`…), its settings files, and what a profile copy leaves out.
- **ProfileName**: clean names, "Copy", "Copy 2", and dated names safe as file names.
- **ProfileFiles**: copy a profile (a ROM or its link never copied), know whether it has saves, keep its saves
  and settings when it's deleted. Nothing half-done is left on failure.
- **SaveBackup**: zipped saves through ArchiveKit's `BackupFolder`, named "<profile> – 2026-11-22 14-05.zip",
  restored only when complete. Only saves go in, never a ROM beside them.
- **TemporaryROM**: a ROM unpacked for one run in a private folder (700, file 600), deleted when the game quits,
  leftovers removed at launch.
- **ProblemReport**: whether a run failed (Stop never is), crash files, and the report zip with about.txt, never a ROM.

macOS 14 or later. No SwiftUI. Depends on [ArchiveKit](https://github.com/matguitarist/ArchiveKit) and
[ProcessKit](https://github.com/matguitarist/ProcessKit).

## Add it to a launcher

```swift
.package(url: "https://github.com/matguitarist/LauncherKit", from: "0.1.0"),
// in the launcher's Kit target:
.product(name: "LauncherKit", package: "LauncherKit"),
```

```swift
import LauncherKit

extension SaveLayout {
    /// Super Metroid writes save.srm (and save.srm.bak) in saves/.
    static let game = SaveLayout(folder: "saves",
                                 settings: ["config.ini", "keybinds.ini", "sm-video.ini"],
                                 files: .matching { $0.hasSuffix(".srm") || $0.hasSuffix(".srm.bak") },
                                 notCopied: ["previous", "update.partial", "rollback.partial"])
}

let saves = SaveLayout.game.saves(game: gameFolder)
let zip = try await SaveBackup(.game).backup(saves: saves, into: backupsFolder, profileName: profile.name)
try await SaveBackup(.game).restore(zip, into: saves)
try ProfileFiles(.game).duplicate(profileFolder, to: copyFolder)
```

## Tests

`swift test`, with real zips in the temporary folder.

## License

MIT
