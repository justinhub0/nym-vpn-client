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
    .product(name: "ConnectionTypes", package: "ServicesMutual")
)

let errorReason: (Package.Dependency, Target.Dependency) = (
    .package(path: "../ServicesMutual"),
    .product(name: "ErrorReason", package: "ServicesMutual", condition: .when(platforms: [.macOS]))
)

let tunnelStatus: (Package.Dependency, Target.Dependency) = (
    .package(path: "../ServicesMutual"),
    .product(name: "TunnelStatus", package: "ServicesMutual")
)

let sentryCocoa: (Package.Dependency, Target.Dependency) = (
    .package(url: "https://github.com/getsentry/sentry-cocoa", .upToNextMinor(from: "8.57.0")),
    .product(name: "Sentry", package: "sentry-cocoa", condition: .when(platforms: [.iOS]))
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
    swiftLog,
    sentryCocoa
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
    ),
    (
        // Bridge target hosting legacy visual primitives ported from
        // `UIComponents`/`Theme`. Delete once anonymous-sign-up Figma
        // designs land. See `Sources/LegacyComponents/README.md`.
        .library(name: "LegacyComponents", targets: ["LegacyComponents"]),
        .target(
            name: "LegacyComponents",
            dependencies: [
                .target(name: "Components")
            ],
            path: "Sources/LegacyComponents"
        )
    )
]

let dependencies: [(Product, Target)] = [
    (
        .library(name: "FeatureFlagsClient", targets: ["FeatureFlagsClient"]),
        .target(
            name: "FeatureFlagsClient",
            dependencies: [
                tca.1,
                sharing.1,
                .target(name: "AppSettingsCore"),
                nymVPNLib.1,
                .target(name: "ConfigurationManagerClient"),
                .target(name: "GRPCManagerClient", condition: .when(platforms: [.macOS]))
            ],
            path: "Sources/Dependencies/FeatureFlagsClient"
        )
    ),
    (
        .library(name: "GatewayManagerClient", targets: ["GatewayManagerClient"]),
        .target(
            name: "GatewayManagerClient",
            dependencies: [
                tca.1,
                sharing.1,
                .target(name: "AppSettingsCore"),
                connectionTypes.1,
                constants.1,
                nymVPNLib.1,
                .target(name: "ConfigurationManagerClient"),
                .target(name: "GRPCManagerClient", condition: .when(platforms: [.macOS])),
                swiftLog.1
            ],
            path: "Sources/Dependencies/GatewayManagerClient"
        )
    ),
    (
        .library(name: "MessagesManagerClient", targets: ["MessagesManagerClient"]),
        .target(
            name: "MessagesManagerClient",
            dependencies: [
                tca.1,
                sharing.1,
                .target(name: "AppSettingsCore"),
                .target(name: "Components"),
                messageModels.1,
                nymVPNLib.1,
                .target(name: "ConfigurationManagerClient"),
                .target(name: "GRPCManagerClient", condition: .when(platforms: [.macOS])),
                swiftLog.1
            ],
            path: "Sources/Dependencies/MessagesManagerClient"
        )
    ),
    (
        .library(name: "NotificationsClient", targets: ["NotificationsClient"]),
        .target(
            name: "NotificationsClient",
            dependencies: [
                tca.1,
                .target(name: "ConnectionManagerClient")
            ],
            path: "Sources/Dependencies/NotificationsClient"
        )
    ),
    (
        .library(name: "SentryClient", targets: ["SentryClient"]),
        .target(
            name: "SentryClient",
            dependencies: [
                tca.1,
                sharing.1,
                .target(name: "AppSettingsCore"),
                sentryCocoa.1
            ],
            path: "Sources/Dependencies/SentryClient"
        )
    ),
    (
        .library(name: "MigrationsClient", targets: ["MigrationsClient"]),
        .target(
            name: "MigrationsClient",
            dependencies: [
                tca.1,
                sharing.1,
                .target(name: "AppSettingsCore"),
                .target(name: "ConfigurationManagerClient")
            ],
            path: "Sources/Dependencies/MigrationsClient"
        )
    ),
    (
        .library(name: "ExternalLinkClient", targets: ["ExternalLinkClient"]),
        .target(
            name: "ExternalLinkClient",
            dependencies: [
                tca.1
            ],
            path: "Sources/Dependencies/ExternalLinkClient"
        )
    ),
    (
        .library(name: "HapticsClient", targets: ["HapticsClient"]),
        .target(
            name: "HapticsClient",
            dependencies: [
                tca.1
            ],
            path: "Sources/Dependencies/HapticsClient"
        )
    ),
    (
        .library(name: "ConnectionManagerClient", targets: ["ConnectionManagerClient"]),
        .target(
            name: "ConnectionManagerClient",
            dependencies: [
                tca.1,
                connectionTypes.1,
                tunnelStatus.1,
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
                messageModels.1,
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
                connectionTypes.1,
                constants.1,
                nymVPNLib.1,
                .target(name: "ConfigurationManagerClient"),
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
                .target(name: "CredentialsManagerClient"),
                tca.1
            ],
            path: "Sources/Features/PassphraseSignIn"
        )
    ),
    (
        .library(name: "ProcessingAccountFeature", targets: ["ProcessingAccountFeature"]),
        .target(
            name: "ProcessingAccountFeature",
            dependencies: [
                .target(name: "Components"),
                .target(name: "LegacyComponents"),
                .target(name: "CredentialsManagerClient"),
                tca.1
            ],
            path: "Sources/Features/ProcessingAccount"
        )
    ),
    (
        .library(name: "GeneratePassphraseFeature", targets: ["GeneratePassphraseFeature"]),
        .target(
            name: "GeneratePassphraseFeature",
            dependencies: [
                .target(name: "Components"),
                .target(name: "LegacyComponents"),
                .target(name: "CredentialsManagerClient"),
                .target(name: "ProcessingAccountFeature"),
                tca.1
            ],
            path: "Sources/Features/GeneratePassphrase"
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
                .target(name: "ExternalLinkClient"),
                .target(name: "GeneratePassphraseFeature"),
                .target(name: "PassphraseSignInFeature"),
                .target(name: "ProcessingAccountFeature"),
                constants.1,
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
        .library(name: "ConnectionStatusFeature", targets: ["ConnectionStatusFeature"]),
        .target(
            name: "ConnectionStatusFeature",
            dependencies: [
                .target(name: "Components"),
                .target(name: "ConnectionManagerClient"),
                tca.1,
                tunnelStatus.1
            ],
            path: "Sources/Features/ConnectionStatus"
        )
    ),
    (
        .library(name: "OneClickFeature", targets: ["OneClickFeature"]),
        .target(
            name: "OneClickFeature",
            dependencies: [
                .target(name: "Components"),
                .target(name: "ConnectionManagerClient"),
                .target(name: "GatewayManagerClient"),
                tca.1,
                sharing.1,
                connectionTypes.1,
                tunnelStatus.1
            ],
            path: "Sources/Features/OneClick"
        )
    ),
    (
        .library(name: "AppFeature", targets: ["AppFeature"]),
        .target(
            name: "AppFeature",
            dependencies: [
                .target(name: "AccountAndDevicesFeature"),
                .target(name: "AppSettingsCore"),
                .target(name: "Components"),
                .target(name: "ConfigurationManagerClient"),
                .target(name: "ConnectionManagerClient"),
                .target(name: "ConnectionStatusFeature"),
                .target(name: "CredentialsManagerClient"),
                .target(name: "FeatureFlagsClient"),
                .target(name: "GatewayManagerClient"),
                .target(name: "GeneratePassphraseFeature"),
                .target(name: "MigrationsClient"),
                .target(name: "MessagesManagerClient"),
                .target(name: "NotificationsClient"),
                .target(name: "OneClickFeature"),
                .target(name: "ProcessingAccountFeature"),
                .target(name: "SantasFeature"),
                .target(name: "SentryClient"),
                .target(name: "SettingsListFeature"),
                .target(name: "SignUpFeature"),
                .target(name: "WelcomeFeature"),
                connectionTypes.1,
                constants.1,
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
                .target(name: "ConfigurationManagerClient"),
                .target(name: "CredentialsManagerClient"),
                .target(name: "GRPCManagerClient", condition: .when(platforms: [.macOS])),
                connectionTypes.1,
                tca.1
            ],
            path: "Sources/Features/Settings/SettingsListFeature"
        )
    ),
    (
        .library(name: "AccountAndDevicesFeature", targets: ["AccountAndDevicesFeature"]),
        .target(
            name: "AccountAndDevicesFeature",
            dependencies: [
                .target(name: "Components"),
                .target(name: "CredentialsManagerClient"),
                connectionTypes.1,
                tca.1
            ],
            path: "Sources/Features/Settings/AccountAndDevicesFeature"
        )
    ),
    (
        .library(name: "SantasFeature", targets: ["SantasFeature"]),
        .target(
            name: "SantasFeature",
            dependencies: [
                tca.1,
                sharing.1,
                .target(name: "AppSettingsCore"),
                .target(name: "Components"),
                .target(name: "ConfigurationManagerClient"),
                .target(name: "GRPCManagerClient", condition: .when(platforms: [.macOS])),
                appVersionProvider.1,
                .product(name: "NymLogger", package: "ServicesMutual")
            ],
            path: "Sources/Features/Settings/SantasFeature"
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
        + features.map(\.1)
        + [
            .testTarget(
                name: "ConnectionStatusFeatureTests",
                dependencies: [
                    "ConnectionStatusFeature",
                    "Components",
                    .target(name: "ConnectionManagerClient"),
                    tca.1,
                    tunnelStatus.1
                ],
                path: "Tests/Features/ConnectionStatus"
            ),
            .testTarget(
                name: "OneClickFeatureTests",
                dependencies: [
                    "OneClickFeature",
                    tca.1,
                    sharing.1,
                    connectionTypes.1,
                    tunnelStatus.1
                ],
                path: "Tests/Features/OneClick"
            ),
            .testTarget(
                name: "SignUpFeatureTests",
                dependencies: [
                    "SignUpFeature",
                    "GeneratePassphraseFeature",
                    "PassphraseSignInFeature",
                    tca.1,
                    constants.1
                ],
                path: "Tests/Features/SignUp"
            ),
            .testTarget(
                name: "GeneratePassphraseFeatureTests",
                dependencies: [
                    "GeneratePassphraseFeature",
                    "ProcessingAccountFeature",
                    tca.1
                ],
                path: "Tests/Features/GeneratePassphrase"
            ),
            .testTarget(
                name: "ProcessingAccountFeatureTests",
                dependencies: [
                    "ProcessingAccountFeature",
                    tca.1
                ],
                path: "Tests/Features/ProcessingAccount"
            ),
            .testTarget(
                name: "SettingsListFeatureTests",
                dependencies: [
                    "SettingsListFeature",
                    tca.1,
                    connectionTypes.1
                ],
                path: "Tests/Features/SettingsList"
            ),
            .testTarget(
                name: "AccountAndDevicesFeatureTests",
                dependencies: [
                    "AccountAndDevicesFeature",
                    "Components",
                    tca.1,
                    connectionTypes.1
                ],
                path: "Tests/Features/AccountAndDevices"
            )
        ],
)
