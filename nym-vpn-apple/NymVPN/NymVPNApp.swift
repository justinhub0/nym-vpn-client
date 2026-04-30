import AppFeature
import AppSettings
// import ConfigurationManager
// import ConnectionManager
// import Constants
import ComposableArchitecture
// import CredentialsManager
// import DeeplinkManager
import ExternalLinkManager
import Extensions
// import FeatureFlagsManager
// import GatewayManager
import Home
// import ImpactGenerator
// import KeyboardManager
import Logging
// import MessagesManager
// import Migrations
import NymLogger
// import NotificationsManager
// import PurchasesManager
// import SentryManager
import SwiftUI
import Theme
#if os(iOS)
import NymVPNLib
#endif

@main
struct NymVPNApp: App {
    private let logFileManager: LogFileManager = {
        let manager = LogFileManager(logFileType: .app)
        initLogger(logDir: LogFileManager.logsDirectory()?.path(), logLevel: .debug, sentryMonitoring: false)
        LoggingSystem.bootstrap { label in
            FileLogHandler(label: label, logFileManager: manager)
        }
        return manager
    }()

    @AppStorage(AppSettingKey.currentAppearance.rawValue)
    private var appearance: AppSetting.Appearance = .automatic

    @Environment(\.scenePhase)
    private var scenePhase

    @ObservedObject private var appSettings = AppSettings.shared
    @ObservedObject private var externalLinkManager = ExternalLinkManager.shared
//    @ObservedObject private var configurationManager = ConfigurationManager.shared
//    @ObservedObject private var connectionManager = ConnectionManager.shared
//    @ObservedObject private var credentialsManager = CredentialsManager.shared
//    @ObservedObject private var featureFlagsManager = FeatureFlagsManager.shared
//    @ObservedObject private var gatewayManager = GatewayManager.shared
//    @ObservedObject private var impactGenerator = ImpactGenerator.shared
//    @ObservedObject private var purchasesManager = PurchasesManager()
//    @State private var deeplinkManager = DeeplinkManager(credentialsManager: CredentialsManager.shared)

//    @State private var homeViewModel = HomeViewModel(
//        appSettings: .shared,
//        connectionManager: .shared,
//        configurationManager: .shared,
//        credentialsManager: .shared,
//        networkMonitor: .shared,
//        externalLinkManager: .shared,
//        gatewayManager: .shared,
//        impactGenerator: .shared,
//        messagesManager: .shared
//    )

    private let store = Store(initialState: AppFeature.State()) { AppFeature() }

    @State private var isSecureScreenVisible = false

    init() {
        ThemeConfiguration.setup()
//        setup()
    }

    var body: some Scene {
        WindowGroup {
            AppFeatureView(store: store)
                .onChange(of: scenePhase) { _, newPhase in
                    configureSecureScreen(with: newPhase)
                }
                .inAppSafari(using: externalLinkManager)
                .overlay {
                    if isSecureScreenVisible {
                        LogoView()
                    }
                }
                .animation(.easeIn, value: isSecureScreenVisible)
                .preferredColorScheme(appearance.colorScheme)
                .onAppear {
                    configureScreenSize()
                }
                .onOpenURL { url in
                    store.send(.urlReceived(url))
                }
//            HomeView(viewModel: homeViewModel)
//                .transition(.slide)
//                .onChange(of: scenePhase) { _, newPhase in
//                    configureSecureScreen(with: newPhase)
//                }
//                .inAppSafari(using: externalLinkManager)
//                .overlay {
//                    if isSecureScreenVisible {
//                        LogoView()
//                    }
//                }
//                .animation(.easeIn, value: isSecureScreenVisible)
//                .preferredColorScheme(appearance.colorScheme)
//                .onAppear {
//                    configureScreenSize()
//                }
//                .onOpenURL { incomingURL in
//                    if incomingURL.scheme == Constants.appUrlScheme.rawValue {
//                        externalLinkManager.inAppSafariURL = nil
//                    }
//                    deeplinkManager.handle(url: incomingURL)
//                }
//                .environmentObject(appSettings)
//                .environmentObject(configurationManager)
//                .environmentObject(connectionManager)
//                .environmentObject(credentialsManager)
//                .environmentObject(externalLinkManager)
//                .environmentObject(featureFlagsManager)
//                .environmentObject(gatewayManager)
//                .environmentObject(impactGenerator)
//                .environmentObject(KeyboardManager.shared)
//                .environmentObject(logFileManager)
//                .environmentObject(purchasesManager)
//                .environment(deeplinkManager)
        }
    }
}

private extension NymVPNApp {
//    func setup() {
//        ThemeConfiguration.setup()
//
//        Task {
//            // Things dependant on environment being set.
//            try await ConfigurationManager.shared.setup()
//            CredentialsManager.shared.setup()
//            FeatureFlagsManager.shared.setup()
//            GatewayManager.shared.setup()
//            MessagesManager.shared.setup()
//            NotificationsManager.shared.setup()
//            SentryManager.shared.setup()
//            Migrations.shared.setup()
//        }
//    }

    func configureScreenSize() {
        guard let screenSize = UIScreen.current?.bounds.size,
              screenSize.width <= 375 && screenSize.height <= 667,
              AppSettings.shared.isSmallScreen != true
        else {
            return
        }
        appSettings.isSmallScreen = true
    }

    func configureSecureScreen(with newPhase: ScenePhase) {
        switch newPhase {
        case .background, .inactive:
            isSecureScreenVisible = true
        case .active:
            isSecureScreenVisible = false
        @unknown default:
            break
        }
    }
}
