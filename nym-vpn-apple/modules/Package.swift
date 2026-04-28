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

let swiftLog: (Package.Dependency, Target.Dependency) = (
    .package(url: "https://github.com/apple/swift-log", from: "1.5.4"),
    .product(name: "Logging", package: "swift-log")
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

let nymVPNRpc: (Package.Dependency, Target.Dependency) = (
    .package(path: "../NymVPNRpc"),
    .product(name: "NymVPNRpc", package: "NymVPNRpc", condition: .when(platforms: [.macOS]))
)

let nymVPNLib: (Package.Dependency, Target.Dependency) = (
    .package(name: "NymVPNLib", path: "../NymVPNLib"),
    .product(name: "NymVPNLib", package: "NymVPNLib", condition: .when(platforms: [.iOS]))
)

let appVersionProvider: (Package.Dependency, Target.Dependency) = (
    .package(path: "../ServicesMutual"),
    .product(name: "AppVersionProvider", package: "ServicesMutual", condition: .when(platforms: [.iOS]))
)

let connectionTypes: (Package.Dependency, Target.Dependency) = (
    .package(path: "../ServicesMutual"),
    .product(name: "ConnectionTypes", package: "ServicesMutual", condition: .when(platforms: [.macOS]))
)

let connectionTypesAll: (Package.Dependency, Target.Dependency) = (
    .package(path: "../ServicesMutual"),
    .product(name: "ConnectionTypes", package: "ServicesMutual")
)

let errorReason: (Package.Dependency, Target.Dependency) = (
    .package(path: "../ServicesMutual"),
    .product(name: "ErrorReason", package: "ServicesMutual", condition: .when(platforms: [.macOS]))
)

let tunnelStatus: (Package.Dependency, Target.Dependency) = (
    .package(path: "../ServicesMutual"),
    .product(name: "TunnelStatus", package: "ServicesMutual", condition: .when(platforms: [.macOS]))
)

let tunnelStatusAll: (Package.Dependency, Target.Dependency) = (
    .package(path: "../ServicesMutual"),
    .product(name: "TunnelStatus", package: "ServicesMutual")
)

let messageModelsMacOS: (Package.Dependency, Target.Dependency) = (
    .package(path: "../ServicesMutual"),
    .product(name: "MessageModels", package: "ServicesMutual", condition: .when(platforms: [.macOS]))
)

let dependencyPackages = [
    tca,
    sharing,
    // messageModels.0 covers all ServicesMutual products:
    // constants, messageModels, nymLogger, connectionTypes, connectionTypesAll, errorReason, tunnelStatus, appVersionProvider, messageModelsMacOS
    messageModels,
    nymVPNRpc,
    nymVPNLib,
    // swiftLog.0 covers swiftLogMacOS (same swift-log package)
    swiftLog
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
            dependencies: [tca.1],
            path: "Sources/Components",
            resources: [
                .copy("Resources/Fonts/LabGrotesque-Bold.ttf"),
                .copy("Resources/Fonts/LabGrotesque-Regular.ttf"),
                .copy("Resources/Fonts/LabGrotesqueMono-Regular.ttf"),
                .copy("Resources/Fonts/LabGrotesqueMono-Bold.ttf"),
                .process("Resources/Colors.xcassets"),
                .process("Resources/Localizable.xcstrings")
            ]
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
                connectionTypesAll.1,
                tunnelStatusAll.1,
                .target(name: "GRPCManagerClient", condition: .when(platforms: [.macOS])),
                swiftLog.1
            ],
            path: "Sources/Dependencies/ConnectionManagerClient"
        )
    ),
    (
        .library(name: "GRPCManagerClient", targets: ["GRPCManagerClient"]),
        .target(
            name: "GRPCManagerClient",
            dependencies: [
                tca.1,
                nymVPNRpc.1,
                connectionTypes.1,
                errorReason.1,
                tunnelStatus.1,
                messageModelsMacOS.1,
                swiftLog.1
            ],
            path: "Sources/Dependencies/GRPCManagerClient"
        )
    ),
    (
        .library(name: "ConfigurationManagerClient", targets: ["ConfigurationManagerClient"]),
        .target(
            name: "ConfigurationManagerClient",
            dependencies: [
                tca.1,
                sharing.1,
                .target(name: "AppSettingsCore"),
                constants.1,
                appVersionProvider.1,
                nymVPNLib.1,
                .target(name: "GRPCManagerClient", condition: .when(platforms: [.macOS])),
                swiftLog.1
            ],
            path: "Sources/Dependencies/ConfigurationManagerClient"
        )
    ),
    (
        .library(name: "CredentialsManagerClient", targets: ["CredentialsManagerClient"]),
        .target(
            name: "CredentialsManagerClient",
            dependencies: [
                tca.1,
                sharing.1,
                .target(name: "AppSettingsCore"),
                connectionTypesAll.1,
                constants.1,
                nymVPNLib.1,
                .target(name: "ConfigurationManagerClient", condition: .when(platforms: [.iOS])),
                .target(name: "GRPCManagerClient", condition: .when(platforms: [.macOS])),
                errorReason.1,
                swiftLog.1
            ],
            path: "Sources/Dependencies/CredentialsManagerClient"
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

let features: [(Product, Target)] = [
    (
        .library(name: "PassphraseSignInFeature", targets: ["PassphraseSignInFeature"]),
        .target(
            name: "PassphraseSignInFeature",
            dependencies: [
                .target(name: "Components"),
                tca.1
            ],
            path: "Sources/Features/PassphraseSignIn"
        )
    ),
    (
        .library(name: "SignInFeature", targets: ["SignInFeature"]),
        .target(
            name: "SignInFeature",
            dependencies: [
                .target(name: "Components"),
                .target(name: "PassphraseSignInFeature"),
                tca.1
            ],
            path: "Sources/Features/SignIn"
        )
    ),
    (
        .library(name: "SignUpFeature", targets: ["SignUpFeature"]),
        .target(
            name: "SignUpFeature",
            dependencies: [
                .target(name: "Components"),
                tca.1
            ],
            path: "Sources/Features/SignUp"
        )
    ),
    (
        .library(name: "WelcomeFeature", targets: ["WelcomeFeature"]),
        .target(
            name: "WelcomeFeature",
            dependencies: [
                .target(name: "Components"),
                .target(name: "SignInFeature"),
                .target(name: "SignUpFeature"),
                tca.1
            ],
            path: "Sources/Features/Welcome"
        )
    ),
    (
        .library(name: "OneClickFeature", targets: ["OneClickFeature"]),
        .target(
            name: "OneClickFeature",
            dependencies: [
                .target(name: "Components"),
                tca.1
            ],
            path: "Sources/Features/OneClick"
        )
    ),
    (
        .library(name: "AppFeature", targets: ["AppFeature"]),
        .target(
            name: "AppFeature",
            dependencies: [
                .target(name: "Components"),
                .target(name: "OneClickFeature"),
                .target(name: "SettingsListFeature"),
                .target(name: "WelcomeFeature"),
                tca.1
            ],
            path: "Sources/Features/App"
        )
    ),
    (
        .library(name: "SettingsListFeature", targets: ["SettingsListFeature"]),
        .target(
            name: "SettingsListFeature",
            dependencies: [
                .target(name: "Components"),
                tca.1
            ],
            path: "Sources/Features/Settings/SettingsListFeature"
        )
    )
]

let package = Package(
    name: "modules",
    defaultLocalization: "en",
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
