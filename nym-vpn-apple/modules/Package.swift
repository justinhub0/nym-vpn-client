// swift-tools-version: 5.10
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

// Third-party packages
let tca: (Package.Dependency, Target.Dependency) = (
    .package(url: "https://github.com/pointfreeco/swift-composable-architecture", exact: "1.25.5"),
    .product(name: "ComposableArchitecture", package: "swift-composable-architecture")
)

let sharing: (Package.Dependency, Target.Dependency) = (
    .package(url: "https://github.com/pointfreeco/swift-sharing", from: "2.0.0"),
    .product(name: "Sharing", package: "swift-sharing")
)

// First-party packages
let legacyAppSettings: (Package.Dependency, Target.Dependency) = (
    .package(path: "../Services"),
    .product(name: "AppSettings", package: "Services")
)

let connectionManager: (Package.Dependency, Target.Dependency) = (
    .package(path: "../Services"),
    .product(name: "ConnectionManager", package: "Services")
)

let constants: (Package.Dependency, Target.Dependency) = (
    .package(path: "../ServicesMutual"),
    .product(name: "Constants", package: "ServicesMutual")
)

let messageModels: (Package.Dependency, Target.Dependency) = (
    .package(path: "../ServicesMutual"),
    .product(name: "MessageModels", package: "ServicesMutual")
)

let theme: (Package.Dependency, Target.Dependency) = (
    .package(path: "../Theme"),
    .product(name: "Theme", package: "Theme")
)

let uiComponents: (Package.Dependency, Target.Dependency) = (
    .package(path: "../UIComponents"),
    .product(name: "UIComponents", package: "UIComponents")
)

let dependencyPackages = [
    tca,
    sharing,
    messageModels, // also covers constants (same ServicesMutual package)
    uiComponents
]

let libraries: [(Product, Target)] = [
    (
        .library(name: "Utils", targets: ["Utils"]),
        .target(
            name: "Utils",
            dependencies: [tca.1],
            path: "Sources/Utils"
        )
    ),
    (
        .library(name: "Components", targets: ["Components"]),
        .target(
            name: "Components",
            dependencies: [
                tca.1,
                uiComponents.1,
                messageModels.1,
                "Utils"
            ],
            path: "Sources/Components"
        )
    )
]

let dependencies: [(Product, Target)] = [
    (
        .library(name: "ConnectionManagerClient", targets: ["ConnectionManagerClient"]),
        .target(
            name: "ConnectionManagerClient",
            dependencies: [
                tca.1
            ],
            path: "Sources/Dependencies/ConnectionManagerClient"
        )
    )
]

let persistence: [(Product, Target)] = [
    (
        .library(name: "AppSettingsCore", targets: ["AppSettingsCore"]),
        .target(
            name: "AppSettingsCore",
            dependencies: [
                sharing.1,
                constants.1
            ],
            path: "Sources/Persistence/AppSettings"
        )
    )
]

let features: [(Product, Target)] = []

let package = Package(
    name: "modules",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products:
        libraries.map(\.0)
        + dependencies.map(\.0)
        + persistence.map(\.0)
        + features.map(\.0),
    dependencies: dependencyPackages.map(\.0),
    targets:
        libraries.map(\.1)
        + dependencies.map(\.1)
        + persistence.map(\.1)
        + features.map(\.1),
)
