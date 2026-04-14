// swift-tools-version: 5.10
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

// Third-party packages
let tca: (Package.Dependency, Target.Dependency) = (
    .package(url: "https://github.com/pointfreeco/swift-composable-architecture", exact: "1.25.5"),
    .product(name: "ComposableArchitecture", package: "swift-composable-architecture")
)

// First-party packages
let appSettings: (Package.Dependency, Target.Dependency) = (
    .package(path: "../Services"),
    .product(name: "AppSettings", package: "Services")
)

let connectionManager: (Package.Dependency, Target.Dependency) = (
    .package(path: "../Services"),
    .product(name: "ConnectionManager", package: "Services")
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
    messageModels,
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
                tca.1,
                appSettings.1,
                connectionManager.1
            ],
            path: "Sources/Dependencies/ConnectionManagerClient"
        )
    )
]

let features: [(Product, Target)] = [
    (
        .library(name: "Proxy", targets: ["Proxy"]),
        .target(
            name: "Proxy",
            dependencies: [
                tca.1,
                theme.1,
                "Components",
            ],
            path: "Sources/Features/Settings/Proxy"
        )
    )
]

let package = Package(
    name: "modules",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products:
        libraries.map(\.0)
        + dependencies.map(\.0)
        + features.map(\.0),
    dependencies: dependencyPackages.map(\.0),
    targets:
        libraries.map(\.1)
        + dependencies.map(\.1)
        + features.map(\.1),
)
