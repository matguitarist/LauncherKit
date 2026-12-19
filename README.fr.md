# LauncherKit

> [English](README.md)

Ce que partagent tous mes lanceurs de jeux, quel que soit le moteur : noms de profils, copie d’un profil et
conservation de ses sauvegardes, sauvegardes zippées, copie temporaire privée d’une ROM (dans un dossier qui lui est
réservé : seuls les dossiers « rom- » suivis d’un UUID sont nettoyés), rapport de problème sans aucune ROM, lecture du
journal d’un recomp (`GameLog`) et modification des fichiers .ini d’un jeu sans toucher aux autres lignes
(`IniFile`). Chaque lanceur dit où vivent ses sauvegardes ; GBALauncherKit s’appuie dessus.

Un second produit, **LauncherKitUI**, contient les écrans que tous les lanceurs partagent, en anglais et en
français : le tableau des profils (`ProfilesTable`), la barre qui dit où sont allées les sauvegardes conservées
(`ProfileNotice`), les dialogues Renommer et Supprimer (`profileDialogs`) et le journal d’une partie dans le
visualiseur de LogKit (`GameLogSheet`), la première page avec la carte où déposer une ROM (`LauncherWelcome`,
`RomDropZone`), la feuille des sauvegardes d’un profil (`SaveBackupsSheet`) et l’annonce d’une nouvelle version du moteur
(`EngineUpdateBanner`), que `EngineUpdateCheck` trouve en comparant les versions publiées sur GitHub au commit fixé par le lanceur.

Le tableau des profils suit le profil de la page Jouer, et Renommer transmet un nom nettoyé (`ProfileName.clean`).

macOS 14 ou plus récent. LauncherKit est sans SwiftUI et dépend de LogKit ; LauncherKitUI dépend aussi de LogKitUI et
d’AppShellKit.

## Licence

MIT
