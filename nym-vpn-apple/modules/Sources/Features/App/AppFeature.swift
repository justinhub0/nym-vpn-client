import AccountAndDevicesFeature
import AppSettingsCore
import Components
import ComposableArchitecture
import ConfigurationManagerClient
import ConnectionManagerClient
import ConnectionStatusFeature
import ConnectionTypes
import Constants
import CredentialsManagerClient
import FeatureFlagsClient
import Foundation
import GatewayManagerClient
import MessagesManagerClient
import MigrationsClient
import NotificationsClient
import OneClickFeature
import SantasFeature
import SentryClient
import Sharing
import SettingsListFeature
import WelcomeFeature

@Reducer
public struct AppFeature {
    @ObservableState
    public struct State {
        @Shared(.currentAppearance) var currentAppearance
        @Presents var snackbar: NymSnackbarFeature.State?
        var drawerContent: AppDrawerContent.State?
        var path = StackState<AppPath.State>()
        var pendingDrawerContent: AppDrawerContent.State?
        var pendingSnackbarAction: SnackbarAction = .clearPassphrase
        var accountSummary: AccountSummary?
        var accountSummaryFetchFailed: Bool = false
        var accountIdentifier: String?
        var connectionStatus = ConnectionStatusFeature.State()
        var deviceIdentifier: String?

        public init() {}
    }

    public enum Action {
        case accountSummaryChanged(AccountSummary?)
        case accountSummaryFetchFailedChanged(Bool)
        case accountIdentifierChanged(String?)
        case connectionStatus(ConnectionStatusFeature.Action)
        case deviceIdentifierChanged(String?)
        case credentialStatusChanged(Bool)
        case drawerContent(AppDrawerContent.Action)
        case drawerWelcomeButtonTapped
        case drawerOneClickButtonTapped
        case drawerTransitionCompleted
        case leadingButtonTapped
        case onTask
        case path(StackActionOf<AppPath>)
        case snackbar(PresentationAction<NymSnackbarFeature.Action>)
        case trailingButtonTapped
        case urlReceived(URL)
    }

    enum SnackbarAction: Equatable {
        case clearPassphrase
        case reconnect
        case relaunchApp
    }

    @Dependency(\.configurationManager)
    var configurationManager
    @Dependency(\.connectionManager)
    var connectionManager
    @Dependency(\.credentialsManager)
    var credentialsManager
    @Dependency(\.featureFlagsClient)
    var featureFlagsClient
    @Dependency(\.gatewayManager)
    var gatewayManagerClient
    @Dependency(\.messagesManager)
    var messagesManagerClient
    @Dependency(\.migrationsClient)
    var migrationsClient
    @Dependency(\.notificationsManager)
    var notificationsClient
    @Dependency(\.relaunchApp)
    var relaunchApp
    @Dependency(\.sentryClient)
    var sentryClient

    public init() {}

    public var body: some ReducerOf<Self> {
        Scope(state: \.connectionStatus, action: \.connectionStatus) {
            ConnectionStatusFeature()
        }
        // swiftlint:disable:next closure_body_length
        Reduce { state, action in
            switch action {
            case .connectionStatus(.delegate(.connectionFailed(let message))):
                state.pendingSnackbarAction = .reconnect
                state.snackbar = NymSnackbarFeature.State(
                    style: .critical,
                    title: "connectionError.title".localizedString,
                    message: message,
                    actionTitle: "connectionError.tryAgain".localizedString
                )
                return .none

            case .connectionStatus(.delegate(.connectionStarted)):
                // Clear a stale connection-error snackbar when a fresh
                // connect attempt starts (avoid showing yesterday's error).
                if state.pendingSnackbarAction == .reconnect {
                    state.snackbar = nil
                    state.pendingSnackbarAction = .clearPassphrase
                }
                return .none

            case .connectionStatus:
                return .none
            case .credentialStatusChanged(let imported):
                if state.drawerContent == nil {
                    state.drawerContent = imported
                        ? .oneClick(OneClickFeature.State())
                        : .welcome(WelcomeFeature.State())
                    return .none
                }
                if !imported {
                    state.path = StackState()
                    state.pendingDrawerContent = nil
                    if state.drawerContent?.is(\.welcome) == false {
                        state.drawerContent = .welcome(WelcomeFeature.State())
                    }
                    return .none
                }
                guard state.drawerContent?.is(\.welcome) == true else { return .none }
                state.drawerContent = .oneClick(OneClickFeature.State())
                return .none
            case .accountSummaryChanged(let summary):
                state.accountSummary = summary
                Self.pushSnapshotToAccountAndDevices(state: &state)
                return .none
            case .accountSummaryFetchFailedChanged(let failed):
                state.accountSummaryFetchFailed = failed
                Self.pushSnapshotToAccountAndDevices(state: &state)
                return .none
            case .accountIdentifierChanged(let id):
                state.accountIdentifier = id
                Self.pushSnapshotToAccountAndDevices(state: &state)
                return .none
            case .deviceIdentifierChanged(let id):
                state.deviceIdentifier = id
                Self.pushSnapshotToAccountAndDevices(state: &state)
                return .none
            case .drawerContent(.welcome(.destination(.presented(.signIn(.destination(.presented(.passphraseSignIn(.loginSucceeded)))))))):
                state.pendingDrawerContent = .oneClick(OneClickFeature.State())
                return .none
            case .drawerContent(.welcome(.destination(.presented(.signIn(.destination(.presented(.passphraseSignIn(.loginFailed(.invalidCredential))))))))):
                state.pendingSnackbarAction = .clearPassphrase
                state.snackbar = NymSnackbarFeature.State(
                    style: .critical,
                    title: "passphraseSignIn.error.title".localizedString,
                    message: "passphraseSignIn.error.message".localizedString,
                    actionTitle: "passphraseSignIn.error.tryAgain".localizedString
                )
                return .none
            case .drawerContent(.welcome(.destination(.presented(.signIn(.destination(.presented(.passphraseSignIn(.loginFailed(.daemonOffline))))))))):
                state.pendingSnackbarAction = .relaunchApp
                state.snackbar = NymSnackbarFeature.State(
                    style: .critical,
                    title: "passphraseSignIn.error.daemon.title".localizedString,
                    message: "passphraseSignIn.error.daemon.message".localizedString,
                    actionTitle: "passphraseSignIn.error.daemon.relaunch".localizedString
                )
                return .none
            case .drawerContent:
                return .none
            case .drawerWelcomeButtonTapped:
                state.pendingDrawerContent = .welcome(WelcomeFeature.State())
                return .none
            case .drawerOneClickButtonTapped:
                state.pendingDrawerContent = .oneClick(OneClickFeature.State())
                return .none
            case .drawerTransitionCompleted:
                if let pending = state.pendingDrawerContent {
                    state.drawerContent = pending
                    state.pendingDrawerContent = nil
                }
                return .none
            case .leadingButtonTapped:
                state.$currentAppearance.withLock { $0 = $0 == .dark ? .light : .dark }
                return .none
            case .onTask:
                return .merge(
                    .run { send in
                        for await event in credentialsManager.observe() {
                            switch event {
                            case .isCredentialImportedChanged(let imported):
                                await send(.credentialStatusChanged(imported))
                            case .accountSummaryChanged(let summary):
                                await send(.accountSummaryChanged(summary))
                            case .accountSummaryFetchFailedChanged(let failed):
                                await send(.accountSummaryFetchFailedChanged(failed))
                            case .accountIdentifierChanged(let id):
                                await send(.accountIdentifierChanged(id))
                            case .deviceIdentifierChanged(let id):
                                await send(.deviceIdentifierChanged(id))
                            default:
                                break
                            }
                        }
                    },
                    .run { send in
                        try await configurationManager.setup()
                        async let connection: Void = connectionManager.setup()
                        async let credentials: Void = credentialsManager.setup()
                        async let flags: Void = featureFlagsClient.setup()
                        async let gateways: Void = gatewayManagerClient.setup()
                        async let messages: Void = messagesManagerClient.setup()
                        async let migrations: Void = migrationsClient.setup()
                        async let notifications: Void = notificationsClient.setup()
                        async let sentry: Void = sentryClient.setup()
                        _ = await (
                            connection, credentials, flags, gateways,
                            messages, migrations, notifications, sentry
                        )
                        let isImported = await MainActor.run { credentialsManager.isValidCredentialImported() }
                        await send(.credentialStatusChanged(isImported))
                        if isImported {
                            let summary = await MainActor.run { credentialsManager.accountSummary() }
                            await send(.accountSummaryChanged(summary))
                            let accountID = await MainActor.run { credentialsManager.accountIdentifier() }
                            await send(.accountIdentifierChanged(accountID))
                            let deviceID = await MainActor.run { credentialsManager.deviceIdentifier() }
                            await send(.deviceIdentifierChanged(deviceID))
                        }
                        let fetchFailed = await MainActor.run { credentialsManager.accountSummaryFetchFailed() }
                        await send(.accountSummaryFetchFailedChanged(fetchFailed))
                    }
                )
            case .path(.element(_, action: .settings(.accountAndDevicesRowTapped))):
                state.path.append(.accountAndDevices(AccountAndDevicesFeature.State(
                    accountSummary: state.accountSummary,
                    accountIdentifier: state.accountIdentifier,
                    deviceIdentifier: state.deviceIdentifier,
                    accountSummaryFetchFailed: state.accountSummaryFetchFailed
                )))
                return .none
            case .path(.element(_, action: .settings(.appVersionTripleTapped))):
                state.path.append(.santasMenu(SantasFeature.State()))
                return .none
            case .path:
                return .none
            case .snackbar(.presented(.actionButtonTapped)):
                let action = state.pendingSnackbarAction
                state.pendingSnackbarAction = .clearPassphrase
                switch action {
                case .clearPassphrase:
                    return .send(.drawerContent(.welcome(.destination(
                        .presented(.signIn(.destination(.presented(.passphraseSignIn(.clearPassphraseText)))))))))
                case .reconnect:
                    // Route through OneClickFeature so the connect logic is
                    // identical to the user tapping the Connect button.
                    return .send(.drawerContent(.oneClick(.connectButtonTapped)))
                case .relaunchApp:
                    return .run { _ in await relaunchApp() }
                }
            case .snackbar(.presented(.dismissButtonTapped)), .snackbar(.dismiss):
                state.pendingSnackbarAction = .clearPassphrase
                return .none
            case .snackbar:
                return .none
            case .trailingButtonTapped:
                state.path.append(.settings(SettingsListFeature.State()))
                return .none
            case .urlReceived(let url):
                return .run { _ in
                    guard url.scheme == Constants.appUrlScheme.rawValue,
                          let components = URLComponents(url: url, resolvingAgainstBaseURL: true)
                    else { return }
                    if components.host == "auth", components.path == "/privy/privateKey" {
                        try await credentialsManager.storeDeeplink(callbackURLString: url.absoluteString)
                    }
                    if components.host == "account", components.path == "/response" {
                        let hasDeeplinkId = components.queryItems?
                            .contains(where: { $0.name == "deeplink_id" }) == true
                        if hasDeeplinkId {
                            try await credentialsManager.storeDeeplink(callbackURLString: url.absoluteString)
                        } else {
                            try await credentialsManager.handleSubscriptionPayment()
                        }
                    }
                }
            }
        }
        .forEach(\.path, action: \.path)
        .ifLet(\.drawerContent, action: \.drawerContent) {
            AppDrawerContent.body
        }
        .ifLet(\.$snackbar, action: \.snackbar) {
            NymSnackbarFeature()
        }
    }

    /// Cached projection of the account-related State fields that the
    /// `AccountAndDevicesFeature` consumes. Centralising the four fields here keeps
    /// path-update sites symmetric and makes adding new fields a one-line change.
    private struct AccountAndDevicesSnapshot {
        let summary: AccountSummary?
        let accountId: String?
        let deviceId: String?
        let fetchFailed: Bool
    }

    /// Walks the navigation stack and applies the current account snapshot to every
    /// `.accountAndDevices` entry so route-specific UI stays in sync with the parent's
    /// observation of the credentials event stream.
    private static func pushSnapshotToAccountAndDevices(state: inout State) {
        let snapshot = AccountAndDevicesSnapshot(
            summary: state.accountSummary,
            accountId: state.accountIdentifier,
            deviceId: state.deviceIdentifier,
            fetchFailed: state.accountSummaryFetchFailed
        )
        for pathId in state.path.ids {
            if case .accountAndDevices(var adState) = state.path[id: pathId] {
                adState.apply(
                    accountSummary: snapshot.summary,
                    accountIdentifier: snapshot.accountId,
                    deviceIdentifier: snapshot.deviceId,
                    accountSummaryFetchFailed: snapshot.fetchFailed
                )
                state.path[id: pathId] = .accountAndDevices(adState)
            }
        }
    }
}
