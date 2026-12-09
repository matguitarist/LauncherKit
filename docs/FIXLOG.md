# Fix log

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
