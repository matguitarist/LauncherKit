# LauncherKit

> [English version](README.md)

Ce que partagent tous mes lanceurs de jeux, quel que soit le moteur : noms de profils (`ProfileName`), copie d’un profil et conservation de ses sauvegardes (`ProfileFiles`), sauvegardes zippées (`SaveBackup`), copie temporaire privée d’une ROM (`TemporaryROM`, dans un dossier réservé où seuls les dossiers « rom- » suivis d’un UUID sont nettoyés), rapport de problème sans aucune ROM (`ProblemReport`), lecture du journal d’un recomp (`GameLog`), modification des fichiers `.ini` sans toucher aux autres lignes (`IniFile`) et détection des mises à jour du moteur (`EngineUpdateCheck`, `LatestRelease`, `BranchUpdateCheck`). Chaque lanceur indique où vivent ses sauvegardes (`SaveLayout`) ; GBALauncherKit s’appuie dessus.

Un second produit, **LauncherKitUI**, regroupe les écrans partagés en anglais et en français : le tableau des profils (`ProfilesTable`), la barre d’état des sauvegardes conservées (`ProfileNotice`, `ProfileMessage`), les dialogues Renommer et Supprimer (`profileDialogs`), le journal d’une partie dans LogKit (`GameLogSheet`), l’accueil avec la zone de dépôt de ROM (`LauncherWelcome`, `RomDropZone`), la feuille des sauvegardes (`SaveBackupsSheet`), les bannières de mise à jour (`EngineUpdateBanner`, `BranchUpdateBanner`), ainsi que `ProfileSettingsSection`, `SettingsErrorSection` et `VolumeRow`.

macOS 14 ou plus récent. `LauncherKit` est sans SwiftUI et dépend d’[ArchiveKit](https://github.com/matguitarist/ArchiveKit), [ProcessKit](https://github.com/matguitarist/ProcessKit) et [LogKit](https://github.com/matguitarist/LogKit) ; `LauncherKitUI` dépend aussi de `LogKitUI` et d’[AppShellKit](https://github.com/matguitarist/AppShellKit).

## L’ajouter à un lanceur

```swift
.package(url: "https://github.com/matguitarist/LauncherKit", from: "0.10.0"),
// dans la cible Kit du lanceur :
.product(name: "LauncherKit", package: "LauncherKit"),
// dans la cible app :
.product(name: "LauncherKitUI", package: "LauncherKit"),
```

## Correctifs et tests

Chaque correctif et la règle qu’il enseigne : [docs/FIXLOG.md](docs/FIXLOG.md).

`swift test`, avec de vraies archives zip dans le dossier temporaire.

## Licence

MIT
