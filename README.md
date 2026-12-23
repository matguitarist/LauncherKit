# LauncherKit

> [Version française](README.fr.md)

What every game launcher of mine shares, whatever the engine. It gathers the copies in AM2R, SM, Chrono, Nocturne and
zOracle Launcher Plus and in GBALauncherKit, which differed only in where each game keeps its saves.

- **SaveLayout**: where one game keeps its saves (`saves/`, `rom/`, `user/`), which files are saves (the whole
  folder, or only `.srm`, `.sav`…), its settings files, and what a profile copy leaves out.
- **ProfileName**: clean names, "Copy", "Copy 2", and dated names safe as file names.
- **ProfileFiles**: copy a profile (a ROM or its link never copied), know whether it has saves, keep its saves
  and settings when it's deleted, in a new folder: a dated name taken the same minute becomes "… 2", and
  `keepSaves` returns the folder it used. Nothing half-done is left on failure, so there is nothing to clean up.
- **SaveBackup**: zipped saves through ArchiveKit's `BackupFolder`, named "<profile> – 2026-11-22 14-05.zip",
  restored only when complete, all or none: a restore that fails changes no save. Only saves go in, never a ROM
  beside them.
- **TemporaryROM**: a ROM unpacked for one run in a private folder (700, file 600), deleted when the game quits,
  leftovers removed at launch. Give it a dedicated folder: `removeLeftovers` deletes only folders named "rom-" and a
  UUID, so a "rom-hacks" folder is never touched.
- **ProblemReport**: whether a run failed (Stop never is), crash files, and the report zip with about.txt, never a ROM.
  `makeZip` is async (`makeZipSync` blocks); files with the same name, or one called about.txt, go in as "name 2".
  The zip itself leaves out ROMs and archives (`standardExcluded`), whatever files it's given.
- **GameLog**: a recomp's log for LogKit's viewer: "[host +0.083s] …" gives the source and time, lines without one
  take the last time, error and warning words set the level (a game can pass its own). A time like "+infs" is left out
  instead of crashing.
- **IniFile**: edits a game's .ini file, changing only the keys it sets and keeping every other line, comment and line
  ending; `key = value` or `key=value`, keys padded to a width, the last line of a key wins. `write(to:unlessSameAs:)`
  leaves an untouched file's date alone.
- **EngineUpdateCheck** and **EngineUpdateState**: whether the engine's project published a release newer than the commit the
  launcher pins (compared commit by commit on GitHub, so a pin made after the last release is never "updated" backwards), the
  commit to build, and the notes of every release since the profile's. Keep the state with `UpdateSchedule`.

**LauncherKitUI**, a second product, holds the screens every launcher shares, in English and French:

- **ProfilesTable**: every profile with its version, last played and play time; click selects, double-click plays,
  the context menu holds the launcher's own actions. The selection follows `current`, the Play page's profile. A launcher with several games adds a column.
- **ProfileNotice** and **ProfileMessage**: the bar under the table that says where kept saves went, or what failed.
- **profileDialogs**: the Rename alert (the new name cleaned with `ProfileName.clean`) and the Delete dialog (Keep
  Saves is the default).
- **GameLogSheet**: one run's log in LogKit's viewer, read with `GameLog.Parser()` unless the launcher passes its own.
- **LauncherWelcome** and **RomDropZone**: the first page, with the dashed card a ROM is dropped on and the check's
  verdict (`RomVerdict`: green, yellow, red). The launcher keeps its words, file types and buttons.
- **SaveBackupsSheet**: a profile's backups: back up now, restore one or a zip, show or trash one. A launcher's own
  buttons, such as Import Save, go in its `extraButtons`.
- **LatestRelease** (in LauncherKit): the same for an engine that is downloaded, around the launcher's own release type;
  **BranchUpdateCheck** for a project without releases, whose newest commit is a test build.
- **BranchUpdateBanner**: new commits, with Update when test builds are on.
- **EngineUpdateBanner**: "<engine> <version> is available" on the Play page, with What's New and Update, and a line that says
  when the launcher wasn't tested with that version yet.
- **ProfileSettingsSection** and **SettingsErrorSection**: the first section of a Settings tab that changes one
  profile's game settings (a Profile picker that switches the Play page's profile, locked with "Quit the game to change
  these settings." while it runs), and the save error under the tab.
- **VolumeRow**: a volume setting for Settings › Sound: a slider between two speakers and the percent beside it, bound
  to a whole number that moves in steps (5 by default) inside a range (0...100 by default). Titled Volume, or the
  launcher's own `Text` (Music, Sound Effects). The launcher reads and writes its game's file.

macOS 14 or later. LauncherKit has no SwiftUI. Depends on [ArchiveKit](https://github.com/matguitarist/ArchiveKit),
[ProcessKit](https://github.com/matguitarist/ProcessKit) and [LogKit](https://github.com/matguitarist/LogKit);
LauncherKitUI also on LogKitUI and [AppShellKit](https://github.com/matguitarist/AppShellKit).

## Add it to a launcher

```swift
.package(url: "https://github.com/matguitarist/LauncherKit", from: "0.10.0"),
// in the launcher's Kit target:
.product(name: "LauncherKit", package: "LauncherKit"),
// in the app target:
.product(name: "LauncherKitUI", package: "LauncherKit"),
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
let kept = try ProfileFiles(.game).keepSaves(game: gameFolder, in: keptFolder) // keptFolder, or "… 2" when taken
```

The screens, with the launcher's SwiftData `Profile` (it needs `uuid`, `name`, `gameVersion`, `lastPlayedAt`
and `playTime`):

```swift
import LauncherKitUI

extension Profile: LauncherProfile {}

ProfilesTable(profiles, current: model.currentProfile?.uuid, message: $model.profileMessage,
              versionTitle: "Egg of Time",
              select: { model.selection = $0.uuid },
              play: { model.selection = $0.uuid; model.sidebar = .play }) { profile in
    ProfileActions(profile: profile)            // the launcher's own menu
}

content.profileDialogs(rename: $model.renameTarget, delete: $model.deleteTarget,
                       onRename: { model.rename($0, to: $1) },
                       onDelete: { model.delete($0, keepSaves: $1) })

GameLogSheet(log: item.log, profileName: item.profileName)    // GameLog.Parser() by default

Section("Sound") {
    VolumeRow(value: $settings.volume)                         // 0...100 in fives
    VolumeRow(Text("Music"), value: $settings.music, step: 1)
}

var config = IniFile.read(game.appending(path: "config.ini"))
config.set("Fullscreen", to: "1", in: "Graphics")
try config.write(to: game.appending(path: "config.ini"), unlessSameAs: nil)
```

## Fixes

Each fix and the rule it teaches: [docs/FIXLOG.md](docs/FIXLOG.md).

## Tests

`swift test`, with real zips in the temporary folder.

## License

MIT
