# Fix log

## 2026-12-09 Keeping saves twice in a minute deleted the first kept saves

Symptom: deleting a profile with Keep Saves, then another with the same name within the minute, failed, and the
saves kept the first time were gone.
Cause: `ProfileFiles.keepSaves` wrote into the dated folder whether or not it was there (`ProfileName.dated` has
minutes only), and on failure removed the whole folder, the earlier kept saves with it.
Fix: `keepSaves` makes a new folder (`makeNewFolder`: "kept", then "kept 2", "kept 3"), returns it, and only
ever removes the folder it made.
Rule: cleanup on failure removes only what this call created; never write into, or delete, a folder that was
there before. When names can collide, pick the next free name and return the one used.
