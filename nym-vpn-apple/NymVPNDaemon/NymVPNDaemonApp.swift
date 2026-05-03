import AppDiscoveryService
import AppFeature
import AppSettings
import AutoUpdater
import AutoUpdates
// import ConfigurationManager
import ComposableArchitecture
import ConnectionManager
import ConnectionTypes
// import Constants
import CredentialsManager
// import DeeplinkManager
// import ExternalLinkManager
// import FeatureFlagsManager
import GatewayManager
// import GRPCManager
// import Home
// import ImpactGenerator
import Logging
// import MessagesManager
// import Migrations
// import NotificationsManager
import NymLogger
// import SentryManager
import SwiftUI
import Theme
import TunnelStatus
import UIComponents

@main
struct NymVPNDaemonApp: App {
    // Must be first, to bootstrap logging
    private let nymLogger = NymLogger()
    private let autoUpdater = AutoUpdater.shared
    private let windowId = "NymVPN"

    @Environment(\.openWindow)
    private var openWindow

    @AppStorage(AppSettingKey.currentAppearance.rawValue)
    private var appearance: AppSetting.Appearance = .automatic

    @NSApplicationDelegateAdaptor(AppDelegate.self)
    private var appDelegate

    @State private var appDiscoveryService = AppDiscoveryService()
    @ObservedObject private var appSettings = AppSettings.shared
    @ObservedObject private var connectionManager = ConnectionManager.shared
    @ObservedObject private var credentialsManager = CredentialsManager.shared
    @ObservedObject private var gatewayManager = GatewayManager.shared
//    @ObservedObject private var configurationManager = ConfigurationManager.shared
//    @ObservedObject private var externalLinkManager = ExternalLinkManager.shared
//    @ObservedObject private var featureFlagsManager = FeatureFlagsManager.shared
//    @ObservedObject private var grpcManager = GRPCManager.shared
//    @ObservedObject private var impactGenerator = ImpactGenerator.shared
//    @State private var deeplinkManager = DeeplinkManager(credentialsManager: CredentialsManager.shared)

//    @State private var homeViewModel = HomeViewModel(
//        appSettings: .shared,
//        connectionManager: .shared,
//        configurationManager: .shared,
//        credentialsManager: .shared,
//        networkMonitor: .shared,
//        grpcManager: .shared,
//        externalLinkManager: .shared,
//        gatewayManager: .shared,
//        impactGenerator: .shared,
//        messagesManager: .shared
//    )

    @StateObject private var checkForUpdatesViewModel = CheckForUpdatesViewModel(updater: AutoUpdater.shared.updater)

    private let store = Store(initialState: AppFeature.State()) { AppFeature() }

    @State private var isDisplayingAlert = false
    @State private var alertTitle = ""
//    @State private var splashScreenDidDisplay = false
    @State private var menuBarImageName = "menubarDisconnected"
    @State private var menuBarConnectButtonState = ConnectButtonState.connect
    @State private var isMenuBarVisible: Bool
    @State private var isQuitModalDisplayed = false

    init() {
        isMenuBarVisible = AppSettings.shared.appMode == .menubarOnly || AppSettings.shared.appMode == .both
        ThemeConfiguration.setup()
//        setup()
    }

    var body: some Scene {
        Window(windowId, id: windowId) {
            AppFeatureView(store: store)
                .frame(minWidth: MagicNumbers.macMinWidth.rawValue, minHeight: MagicNumbers.macMinHeight.rawValue)
                .onAppear {
                    DispatchQueue.main.async {
                        appDelegate.bringWindowToFront()
                    }
                }
                .onDisappear {
                    if autoUpdater.didPrepareForQuit {
                        quitApp()
                    }
                }
                .onOpenURL { url in
                    store.send(.urlReceived(url))
                }
                .alert(alertTitle, isPresented: $isDisplayingAlert) {
                    Button("ok".localizedString, role: .cancel) { }
                }
                .overlay {
                    quitModalOverlay()
                }
                .environment(appDiscoveryService)
//            NavigationStack {
//                HomeView(viewModel: homeViewModel)
//                    .transition(.slide)
//            }
//            .frame(minWidth: MagicNumbers.macMinWidth.rawValue, minHeight: MagicNumbers.macMinHeight.rawValue)
//            .onAppear {
//                DispatchQueue.main.async {
//                    appDelegate.bringWindowToFront()
//                }
//            }
//            .onDisappear {
//                if autoUpdater.didPrepareForQuit {
//                    quitApp()
//                }
//            }
//            .onOpenURL { incomingURL in
//                deeplinkManager.handle(url: incomingURL)
//            }
//            .alert(alertTitle, isPresented: $isDisplayingAlert) {
//                Button("ok".localizedString, role: .cancel) { }
//            }
//            .overlay {
//                quitModalOverlay()
//            }
//            .environmentObject(appSettings)
//            .environmentObject(configurationManager)
//            .environmentObject(connectionManager)
//            .environmentObject(credentialsManager)
//            .environmentObject(externalLinkManager)
//            .environmentObject(featureFlagsManager)
//            .environmentObject(gatewayManager)
//            .environmentObject(grpcManager)
//            .environmentObject(impactGenerator)
//            .environmentObject(nymLogger.logFileManager)
//            .environment(deeplinkManager)
//            .environment(appDiscoveryService)
        }
        .onChange(of: appSettings.appMode) { _, newMode in
            appDelegate.configureActivationPolicy(with: newMode)
            configureApp(for: AppSettings.shared.appMode)
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: MagicNumbers.macMinWidth.rawValue, height: MagicNumbers.macMinHeight.rawValue)
        .commands {
            CommandGroup(replacing: .newItem, addition: {})
            CommandGroup(replacing: .appTermination) {
                Button("quit.NymVPN".localizedString) {
                    isQuitModalDisplayed = true
                }
                .keyboardShortcut("q", modifiers: .command)
            }
            CommandGroup(after: .appInfo) {
                CheckForUpdatesView(viewModel: checkForUpdatesViewModel)
            }
        }
        menuBarExtraView()
    }
}

private extension NymVPNDaemonApp {
//    func setup() {
//        ThemeConfiguration.setup()
//        Task {
//            // Things dependant on environment beeing set.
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
}

private extension NymVPNDaemonApp {
    @ViewBuilder
    func quitModalOverlay() -> some View {
        if isQuitModalDisplayed {
            QuitAppModal(
                isDisplayed: $isQuitModalDisplayed,
                closeAction: {
                    closeWindow()
                }, quitAction: {
                    quitApp()
                }
            )
            .transition(.opacity)
            .animation(.easeInOut, value: isQuitModalDisplayed)
        }
    }
}

// MARK: - Menubar -
private extension NymVPNDaemonApp {
    func configureApp(for mode: AppSetting.AppMode) {
        switch mode {
        case .menubarOnly:
            isMenuBarVisible = true
        case .dockOnly:
            isMenuBarVisible = false
        case .both:
            isMenuBarVisible = true
        }
    }

    func updateImageName(with status: TunnelStatus) {
        switch status {
        case .connected:
            menuBarImageName = "menubarConnected"
        case .connecting, .reasserting, .restarting:
            menuBarImageName = "menubarConnecting"
        case .disconnected, .offline, .offlineReconnect, .unknown:
            menuBarImageName = "menubarDisconnected"
        case .disconnecting:
            menuBarImageName = "menubarDisconnected"
        case .error:
            menuBarImageName = "menubarError"
        }
    }

    var menuBarNSImage: NSImage {
        let image = NSImage(named: menuBarImageName) ?? NSImage()
        image.size = NSSize(width: 25, height: 18)
        image.isTemplate = true
        return image
    }

    func menuBarExtraView() -> some Scene {
        MenuBarExtra(isInserted: $isMenuBarVisible) {
            menuBarItemContent()
        } label: {
            Image(nsImage: menuBarNSImage)
        }
        .menuBarExtraStyle(.menu)
        .onChange(of: connectionManager.currentTunnelStatus) { _, status in
            updateImageName(with: status)
            menuBarConnectButtonState = ConnectButtonState(
                tunnelStatus: status,
                isCredentialImported: credentialsManager.isValidCredentialImported
            )
        }
    }

    func closeWindow() {
        @Environment(\.dismissWindow)
        var dismissWindow
        dismissWindow(id: windowId)
    }

    func quitApp() {
        appDelegate.shouldTerminate = true
        NSApplication.shared.terminate(self)
    }

    @ViewBuilder
    func menuBarItemContent() -> some View {
        connectDisconnectButton()
        connectionDetails()
        Button("menuBar.openApp".localizedString) {
            appDelegate.bringWindowToFront()
        }
        .keyboardShortcut("o")
        Divider()
        Button("quit.NymVPN".localizedString) {
            quitApp()
        }
    }

    @ViewBuilder
    func connectDisconnectButton() -> some View {
        if menuBarConnectButtonState.menuBarItemIsAction {
            Button(menuBarConnectButtonState.localizedTitle) {
                Task { @MainActor in
                    try? await connectionManager.connectDisconnect()
                }
            }
        } else {
            Text(menuBarConnectButtonState.localizedTitle)
        }
        Divider()
    }

    @ViewBuilder
    func connectionDetails() -> some View {
        if let entry = resolvedEntryName(),
           let exit = resolvedExitName() {
            let statusButtonConfig = StatusButtonConfig(
                tunnelStatus: connectionManager.currentTunnelStatus,
                hasInternet: true
            )

            if connectionManager.currentTunnelStatus == .connected {
                Text("\(statusButtonConfig.rawValue.localizedString)")
                Text("\("home.entryHop".localizedString): \(entry)")
                Text("\("home.exitHop".localizedString): \(exit)")
                Divider()
            }
        }
    }

    /// Returns the user-facing name of the gateway the daemon actually
    /// selected (`connectionInfoData`) when the tunnel is up, falling back
    /// to the user-selected entry while disconnected/connecting so the
    /// pre-connect placeholder still resolves to a country.
    private func resolvedEntryName() -> String? {
        if connectionManager.currentTunnelStatus == .connected,
           let entryId = connectionManager.connectionInfoData?.entryGatewayId,
           let resolved = resolvedGatewayName(forId: entryId, nodeType: .entry) {
            return resolved
        }
        guard let title = gatewayManager.userFriendlyTitle(with: connectionManager.entryGateway) else {
            return nil
        }
        return gatewayManager.localizedCountry(with: title)?.name ?? title
    }

    private func resolvedExitName() -> String? {
        if connectionManager.currentTunnelStatus == .connected,
           let exitId = connectionManager.connectionInfoData?.exitGatewayId,
           let resolved = resolvedGatewayName(forId: exitId, nodeType: .exit) {
            return resolved
        }
        guard let title = gatewayManager.userFriendlyTitle(with: connectionManager.exitRouter) else {
            return nil
        }
        return gatewayManager.localizedCountry(with: title)?.name ?? title
    }

    /// Resolves a raw gateway identifier to a country name (or the gateway
    /// moniker as a last resort) so the menu bar matches the in-app
    /// "actually connected to" copy.
    private func resolvedGatewayName(forId id: String, nodeType: NodeType) -> String? {
        if let country = gatewayManager.country(with: id, nodeType: nodeType)?.name {
            return country
        }
        return gatewayManager.moniker(with: id)
    }
}
