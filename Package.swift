// swift-tools-version: 6.0
import PackageDescription

/// What every game launcher of mine shares, whatever the engine: profile names, copying a profile and keeping its
/// saves, zipped save backups, a ROM's private temporary copy, and a problem report. Each launcher says where its
/// saves live; GBALauncherKit builds on it.
let package = Package(
    name: "LauncherKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LauncherKit", targets: ["LauncherKit"]),
    ],
    dependencies: [
        .package(url: "https://github.com/matguitarist/ArchiveKit", from: "0.2.0"),
        .package(url: "https://github.com/matguitarist/ProcessKit", from: "0.2.1"),
    ],
    targets: [
        .target(name: "LauncherKit", dependencies: [.product(name: "ArchiveKit", package: "ArchiveKit"),
                                                    .product(name: "ProcessKit", package: "ProcessKit")]),
        .testTarget(name: "LauncherKitTests", dependencies: ["LauncherKit"]),
    ]
)
