# LauncherKit

> [English](README.md)

Ce que partagent tous mes lanceurs de jeux, quel que soit le moteur : noms de profils, copie d’un profil et
conservation de ses sauvegardes, sauvegardes zippées, copie temporaire privée d’une ROM et rapport de problème. Chaque
lanceur dit où vivent ses sauvegardes ; GBALauncherKit s’appuie dessus.

Un second produit, **LauncherKitUI**, contient les écrans que tous les lanceurs partagent, en anglais et en
français : le tableau des profils (`ProfilesTable`), la barre qui dit où sont allées les sauvegardes conservées
(`ProfileNotice`), les dialogues Renommer et Supprimer (`profileDialogs`) et le journal d’une partie dans le
visualiseur de LogKit (`GameLogSheet`), la première page avec la carte où déposer une ROM (`LauncherWelcome`,
`RomDropZone`) et la feuille des sauvegardes d’un profil (`SaveBackupsSheet`).

macOS 14 ou plus récent. LauncherKit est sans SwiftUI ; LauncherKitUI dépend aussi de LogKit et d’AppShellKit.

## Licence

MIT
