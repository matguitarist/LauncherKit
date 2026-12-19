# LauncherKit

What every game launcher of mine shares, whatever the engine: profile names and files, save backups, a ROM's
private temporary copy, and problem reports. Each launcher describes its game with a `SaveLayout`. GBALauncherKit
builds on it. A change here reaches every launcher at its next package update, so keep the API stable and additive.

Shared rules for how every project is laid out and named:
@~/.claude/project-layout.md

## Layout

- `Sources/LauncherKit/` Foundation and LogKit only (no SwiftUI): `SaveLayout`, `ProfileName`, `ProfileFiles`,
  `SaveBackup`, `TemporaryROM`, `ProblemReport`, `GameLog` (a recomp's log for LogKit), `IniFile`, and updates of the game's engine:
  `EngineUpdateCheck` (built from sources), `LatestRelease` (downloaded), `BranchUpdateCheck` (no releases).
- `Sources/LauncherKitUI/` SwiftUI: `ProfilesTable`, `ProfileNotice`, `profileDialogs`, `GameLogSheet`, `LauncherWelcome`,
  `RomDropZone`, `SaveBackupsSheet`, `VolumeRow`, `ProfileSettingsSection`, `SettingsErrorSection`, `EngineUpdateBanner`, `BranchUpdateBanner`, with their
  words in `Resources/Localizable.xcstrings`.
- `Tests/LauncherKitTests/` Swift Testing, with folders and zips in the temporary directory.

## Rules

- Never copies, zips, uploads or keeps a ROM. A ROM unpacked for a run lives in a private folder and is deleted after.
- Nothing half-done: a copy, a kept save, a restore either finishes or leaves things as they were.
- LauncherKit shows no words. LauncherKitUI's words are its own, with French in its catalog (a test checks); a
  game's own words (a version column, an empty page) come from the launcher.
- Add a test for every change. `swift build && swift test` pass with no warnings, then CI on macOS.
- Release: tag `x.y.z` and push the tag; launchers use `from:`. GBALauncherKit builds on it: tag LauncherKit first,
  then raise GBALauncherKit's `from:`.
- `AGENTS.md` is a symlink to this file: edit CLAUDE.md only.
- Bugs fixed and their rules: `docs/FIXLOG.md`, newest first.

## Git

Commit after each working change, with a message that says what a launcher can now do.
