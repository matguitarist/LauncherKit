// swift-tools-version: 6.0
import PackageDescription

/// What every game launcher of mine shares, whatever the engine: profile names, copying a profile and keeping its
/// saves, zipped save backups, a ROM's private temporary copy, and a problem report. Each launcher says where its
/// saves live; GBALauncherKit builds on it.
let package = Package(
    name: "LauncherKit",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LauncherKit", targets: ["LauncherKit"]),
        // The screens every launcher shares: the Profiles table, its dialogs and notice, and the game log sheet.
        .library(name: "LauncherKitUI", targets: ["LauncherKitUI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/matguitarist/ArchiveKit", from: "0.2.0"),
        .package(url: "https://github.com/matguitarist/ProcessKit", from: "0.2.1"),
        .package(url: "https://github.com/matguitarist/LogKit", from: "0.6.0"),
        .package(url: "https://github.com/matguitarist/AppShellKit", from: "0.1.0"),
        .package(url: "https://github.com/matguitarist/DownloadKit", from: "0.3.0"),
    ],
    targets: [
        .target(name: "LauncherKit", dependencies: [.product(name: "ArchiveKit", package: "ArchiveKit"),
                                                    .product(name: "ProcessKit", package: "ProcessKit"),
                                                    .product(name: "LogKit", package: "LogKit"),
                                                    .product(name: "DownloadKit", package: "DownloadKit")]),
        .target(name: "LauncherKitUI", dependencies: ["LauncherKit",
                                                      .product(name: "LogKitUI", package: "LogKit"),
                                                      .product(name: "AppShellKit", package: "AppShellKit")],
                resources: [.process("Resources")]),
        .testTarget(name: "LauncherKitTests", dependencies: ["LauncherKit", "LauncherKitUI",
                                                             .product(name: "DownloadKit", package: "DownloadKit")]),
    ]
)
