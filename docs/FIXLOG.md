# Fix log

## 2026-12-19 Saving a setting could erase the rest of the game's .ini file

Symptom: found in review. In a file with one byte that isn't UTF-8 (a name typed on Windows), every setting read as
missing, and the next change wrote a file with only that change. In a file starting with a byte order mark, the first
section was not found and was added a second time at the end.
Cause: `IniFile.read` took "can't decode as UTF-8" for "no file yet" and used the fallback; the mark was part of the
first line, so "[General]" didn't match.
Fix: `read` falls back to Latin-1, which reads any bytes, and uses the fallback only when there is no file; `init` drops
the mark.
Rule: before writing a file back, a failed read and a missing file are two different cases.

## 2026-12-09 The game log sheet opened blank, with no title and no toolbar

Symptom: since 0.4.0, Show Log opened an empty sheet: no "Log — <profile>" title, no Close or Show in Finder, no
lines.
Cause: the viewer started as nil and was made by `onChange(of: log, initial: true)` on a `Group` that held nothing
while the viewer was nil. A view with no content gets none of its modifiers, so the onChange never ran, and the
title and toolbar on that same Group went with it.
Fix: `GameLogSheet` puts the onChange on the `NavigationStack`, which is always there, and the Group shows
`Color.clear` until the viewer exists. A test hosts the sheet in an `NSHostingView` and checks the window title and
that one viewer is made per log.
Rule: never hang the code that makes a view's content (`onChange(initial:)`, `task`, `onAppear`), or its title and
toolbar, on a container that can be empty; put it on a view that is always drawn, and give every `if let` an else.

## 2026-12-09 The game log sheet built its viewer again on every redraw

Symptom: `GameLogSheet` made a new `LogViewerModel` each time SwiftUI rebuilt the view, then threw it away; a sheet
shown again for another log could keep the first log's viewer.
Cause: `init` passed a new model to `State(initialValue:)`, which is evaluated on every init and kept only the first
time, whatever `log` is later.
Fix: the viewer is an optional `@State`, made by `GameLogSheet.makeViewer` in `onChange(of: log, initial: true)`;
`parser` defaults to `GameLog.Parser()`.
Rule: never build a reference-type model in a view's `init` for `@State`; make it once in `onChange(initial:)` or
`task(id:)` keyed on the input it depends on.

## 2026-12-09 Rename could give a profile an empty name

Symptom: renaming a profile to "   " or " Run  " passed the text as typed to the launcher, so a profile could end up
with a blank name or stray spaces.
Cause: `profileDialogs` handed `onRename` the field's raw text.
Fix: `ProfileDialogs.cleanName` runs `ProfileName.clean` with the old name as the fallback before `onRename`.
Rule: clean text a person typed where the shared dialog takes it, so every caller gets the same rules.

## 2026-12-09 The Profiles table didn't follow the profile on the Play page

Symptom: after a new profile was made or the Play page switched profiles, the Profiles table still highlighted the
old one.
Cause: `ProfilesTable` set its selection from `current` only in `onAppear`.
Fix: `onChange(of: current, initial: true)` sets it through `ProfilesTable.selection(current:in:)`.
Rule: view state seeded from an input follows that input with `onChange(of:initial: true)`, never `onAppear` alone.

## 2026-12-09 Cleaning up leftover ROMs could delete a folder named "rom-…"

Symptom: at launch, `TemporaryROM.removeLeftovers` deleted any file or folder in its root whose name began with
"rom-", such as a "rom-hacks" folder the player or the launcher kept there.
Cause: the leftover test was `hasPrefix("rom-")`, which says nothing about who made the folder.
Fix: `removeLeftovers` removes only folders named "rom-" and a valid UUID, exactly as `TemporaryROM.write` names
them, and the doc says `root` must be a dedicated folder.
Rule: a cleanup that deletes by name must match the exact name its own writer gives (prefix plus a UUID), only of the
kind it made (a folder), in a folder only it uses; a prefix alone is never proof of ownership.

## 2026-12-09 A problem report with two logs of the same name failed

Symptom: "Make Report" failed (`ProblemReport.Failure.zipFailed`) when two files had the same name in different
folders, or the game had a file called about.txt.
Cause: `makeZip` passed the player's files straight to `zip -j`, which drops folder names and refuses two
entries with the same name.
Fix: `makeZip` stages about.txt and each file under a unique name ("session 2.log") and zips the staging folder;
it is async now, through `Shell.run`, with `makeZipSync` beside it.
Rule: before flattening paths into one folder or archive, give every item a unique name, compared without case.

## 2026-12-09 A restore that failed partway lost a save

Symptom: restoring a backup with `.matching` saves threw, and a save that was in the folder before was gone.
Cause: `SaveBackup.restore` removed each target and then copied the backup's file in; when the copy failed, the
save it replaced was already deleted, and the saves before it were already replaced.
Fix: `SaveBackup.replace` copies every save beside its target under a hidden name first, then swaps each in with
`replaceItemAt`, keeping what it replaced until all are in and putting it back on failure.
Rule: never delete the thing being replaced before its replacement is complete on the same disk; copy to a
temporary name, then swap atomically, and keep the old one until the whole set is in.

## 2026-12-09 Keeping saves twice in a minute deleted the first kept saves

Symptom: deleting a profile with Keep Saves, then another with the same name within the minute, failed, and the
saves kept the first time were gone.
Cause: `ProfileFiles.keepSaves` wrote into the dated folder whether or not it was there (`ProfileName.dated` has
minutes only), and on failure removed the whole folder, the earlier kept saves with it.
Fix: `keepSaves` makes a new folder (`makeNewFolder`: "kept", then "kept 2", "kept 3"), returns it, and only
ever removes the folder it made.
Rule: cleanup on failure removes only what this call created; never write into, or delete, a folder that was
there before. When names can collide, pick the next free name and return the one used.
