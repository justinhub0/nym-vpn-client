import AccountAndDevicesFeature
import Components
import ComposableArchitecture
import ConfigurationManagerClient
import ConnectionManagerClient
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
import SentryClient
import SettingsListFeature
import WelcomeFeature

@Reducer
public struct AppFeature {
    @ObservableState
    public struct State {
        @Presents var snackbar: NymSnackbarFeature.State?
        var drawerContent: AppDrawerContent.State = .welcome(WelcomeFeature.State())
        var path = StackState<AppPath.State>()
        var pendingDrawerContent: AppDrawerContent.State?
        var pendingSnackbarAction: SnackbarAction = .clearPassphrase
        var accountSummary: AccountSummary?
        var accountIdentifier: String?
        var deviceIdentifier: String?

        public init() {}
    }

    public enum Action {
        case accountSummaryChanged(AccountSummary?)
        case accountIdentifierChanged(String?)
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
        // swiftlint:disable:next closure_body_length
        CombineReducers {
            Scope(state: \.drawerContent, action: \.drawerContent) {
                AppDrawerContent.body
            }
            // swiftlint:disable:next closure_body_length
            Reduce { state, action in
                switch action {
                case .credentialStatusChanged(let imported):
                    guard imported, state.drawerContent.is(\.welcome) else { return .none }
                    state.drawerContent = .oneClick(OneClickFeature.State())
                    return .none
                case .accountSummaryChanged(let summary):
                    state.accountSummary = summary
                    for id in state.path.ids {
                        if case .accountAndDevices(var adState) = state.path[id: id] {
                            adState.apply(
                                accountSummary: summary,
                                accountIdentifier: adState.accountIdentifier,
                                deviceIdentifier: adState.deviceIdentifier
                            )
                            state.path[id: id] = .accountAndDevices(adState)
                        }
                    }
                    return .none
                case .accountIdentifierChanged(let id):
                    state.accountIdentifier = id
                    for pathId in state.path.ids {
                        if case .accountAndDevices(var adState) = state.path[id: pathId] {
                            adState.apply(
                                accountSummary: state.accountSummary,
                                accountIdentifier: id,
                                deviceIdentifier: adState.deviceIdentifier
                            )
                            state.path[id: pathId] = .accountAndDevices(adState)
                        }
                    }
                    return .none
                case .deviceIdentifierChanged(let id):
                    state.deviceIdentifier = id
                    for pathId in state.path.ids {
                        if case .accountAndDevices(var adState) = state.path[id: pathId] {
                            adState.apply(
                                accountSummary: state.accountSummary,
                                accountIdentifier: adState.accountIdentifier,
                                deviceIdentifier: id
                            )
                            state.path[id: pathId] = .accountAndDevices(adState)
                        }
                    }
                    return .none
                case .drawerContent(.welcome(.destination(
                    .presented(.signIn(.destination(.presented(.passphraseSignIn(.loginSucceeded)))))))):
                    state.pendingDrawerContent = .oneClick(OneClickFeature.State())
                    return .none
                // swiftlint:disable:next switch_case_on_newline
                case .drawerContent(.welcome(.destination(.presented(.signIn(.destination(.presented(.passphraseSignIn(.loginFailed(.invalidCredential))))))))):
                    state.pendingSnackbarAction = .clearPassphrase
                    state.snackbar = NymSnackbarFeature.State(
                        style: .critical,
                        title: "passphraseSignIn.error.title".localizedString,
                        message: "passphraseSignIn.error.message".localizedString,
                        actionTitle: "passphraseSignIn.error.tryAgain".localizedString
                    )
                    return .none
                // swiftlint:disable:next switch_case_on_newline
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
                        }
                    )
                case .path(.element(_, action: .settings(.accountAndDevicesRowTapped))):
                    state.path.append(.accountAndDevices(AccountAndDevicesFeature.State(
                        accountSummary: state.accountSummary,
                        accountIdentifier: state.accountIdentifier,
                        deviceIdentifier: state.deviceIdentifier
                    )))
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
        }
        .ifLet(\.$snackbar, action: \.snackbar) {
            NymSnackbarFeature()
        }
    }
}
