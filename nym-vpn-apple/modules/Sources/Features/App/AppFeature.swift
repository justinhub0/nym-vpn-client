import Components
import ComposableArchitecture
import ConfigurationManagerClient
import ConnectionManagerClient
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
        var pendingDrawerContent: AppDrawerContent.State? = nil

        public init() {}
    }

    public enum Action {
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

    @Dependency(\.configurationManager) var configurationManager
    @Dependency(\.connectionManager) var connectionManager
    @Dependency(\.credentialsManager) var credentialsManager
    @Dependency(\.featureFlagsClient) var featureFlagsClient
    @Dependency(\.gatewayManager) var gatewayManagerClient
    @Dependency(\.messagesManager) var messagesManagerClient
    @Dependency(\.migrationsClient) var migrationsClient
    @Dependency(\.notificationsManager) var notificationsClient
    @Dependency(\.sentryClient) var sentryClient

    public init() {}

    public var body: some ReducerOf<Self> {
        CombineReducers {
            Scope(state: \.drawerContent, action: \.drawerContent) {
                AppDrawerContent.body
            }
            Reduce { state, action in
                switch action {
                case .drawerContent(.welcome(.destination(.presented(.signIn(.destination(.presented(.passphraseSignIn(.loginSucceeded)))))))):
                    state.pendingDrawerContent = .oneClick(OneClickFeature.State())
                    return .none
                case .drawerContent(.welcome(.destination(.presented(.signIn(.destination(.presented(.passphraseSignIn(.loginFailed)))))))):
                    state.snackbar = NymSnackbarFeature.State(
                        style: .critical,
                        title: "passphraseSignIn.error.title".localizedString,
                        message: "passphraseSignIn.error.message".localizedString,
                        actionTitle: "passphraseSignIn.error.tryAgain".localizedString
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
                    return .run { [
                        configurationManager,
                        connectionManager,
                        credentialsManager,
                        featureFlagsClient,
                        gatewayManagerClient,
                        messagesManagerClient,
                        migrationsClient,
                        notificationsClient,
                        sentryClient
                    ] _ in
                        // ConfigurationManager must complete first — others depend on env
                        try await configurationManager.setup()
                        async let _connection: Void = connectionManager.setup()
                        async let _credentials: Void = credentialsManager.setup()
                        async let _flags: Void = featureFlagsClient.setup()
                        async let _gateways: Void = gatewayManagerClient.setup()
                        async let _messages: Void = messagesManagerClient.setup()
                        async let _migrations: Void = migrationsClient.setup()
                        async let _notifications: Void = notificationsClient.setup()
                        async let _sentry: Void = sentryClient.setup()
                        _ = await (_connection, _credentials, _flags, _gateways, _messages, _migrations, _notifications, _sentry)
                    }
                case .path:
                    return .none
                case .snackbar(.presented(.actionButtonTapped)):
                    return .send(.drawerContent(.welcome(.destination(.presented(.signIn(.destination(.presented(.passphraseSignIn(.clearPassphraseText)))))))))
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
                            let hasDeeplinkId = components.queryItems?.contains(where: { $0.name == "deeplink_id" }) == true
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
