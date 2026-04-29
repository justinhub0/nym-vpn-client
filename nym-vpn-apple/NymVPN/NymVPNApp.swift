import AppFeature
import AppSettings
import ComposableArchitecture
import Extensions
import ExternalLinkManager
import Home
import KeyboardManager
import Logging
import NymLogger
import PurchasesManager
import SwiftUI
import Theme
import UIKit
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
    @ObservedObject private var purchasesManager = PurchasesManager()

    private let store = Store(initialState: AppFeature.State()) { AppFeature() }

    @State private var isSecureScreenVisible = false

    init() {
        ThemeConfiguration.setup()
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
                .environmentObject(appSettings)
                .environmentObject(KeyboardManager.shared)
                .environmentObject(logFileManager)
                .environmentObject(purchasesManager)
        }
    }
}

private extension NymVPNApp {
    func configureScreenSize() {
        guard let screenSize = UIScreen.current?.bounds.size,
              screenSize.width <= 375 && screenSize.height <= 667,
              AppSettings.shared.isSmallScreen != true
        else { return }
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
