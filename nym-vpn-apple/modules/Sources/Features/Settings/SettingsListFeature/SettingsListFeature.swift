import ComposableArchitecture
import Components
import ConnectionTypes
import CredentialsManagerClient

@Reducer
public struct SettingsListFeature {
    @ObservableState
    public struct State: Equatable {
        var appVersion: String
        var credentialState: CredentialState = .signedOut
        var daemonVersion: String?
        var isAirportingEnabled: Bool
        var isAppInSystemTrayEnabled: Bool
        var isIPv6SupportEnabled: Bool
        var isKillSwitchEnabled: Bool
        var isLANBypassEnabled: Bool
        var isLaunchAtStartupEnabled: Bool

        /// A persistent `.critical` banner shown when the user's plan has lapsed.
        /// Returns `nil` when no banner should be displayed.
        var expiredSubscriptionBanner: NymSnackbar.Item? {
            guard case .signedIn(.noActivePlan) = credentialState else { return nil }
            return NymSnackbar.Item(
                style: .critical,
                title: "settings.list.subscriptionExpired.title".localizedString,
                message: "settings.list.subscriptionExpired.message".localizedString,
                actionTitle: "renewNow".localizedString
            )
        }

        public init(
            appVersion: String = "",
            daemonVersion: String? = nil,
            isAirportingEnabled: Bool = false,
            isAppInSystemTrayEnabled: Bool = false,
            isIPv6SupportEnabled: Bool = false,
            isKillSwitchEnabled: Bool = false,
            isLANBypassEnabled: Bool = false,
            isLaunchAtStartupEnabled: Bool = false
        ) {
            self.appVersion = appVersion
            self.daemonVersion = daemonVersion
            self.isAirportingEnabled = isAirportingEnabled
            self.isAppInSystemTrayEnabled = isAppInSystemTrayEnabled
            self.isIPv6SupportEnabled = isIPv6SupportEnabled
            self.isKillSwitchEnabled = isKillSwitchEnabled
            self.isLANBypassEnabled = isLANBypassEnabled
            self.isLaunchAtStartupEnabled = isLaunchAtStartupEnabled
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case accountAndDevicesRowTapped
        case antiCensorshipRowTapped
        case appShortcutsRowTapped
        case credentialStatusChanged(Bool)
        case accountSummaryChanged(AccountSummary?)
        case legalRowTapped
        case logOutRowTapped
        case logsAndDataRowTapped
        case notificationsRowTapped
        case onTask
        case passphraseRowTapped
        case powerManagementRowTapped
        case quitNymVPNTapped
        case renewNowTapped
        case splitTunnelingRowTapped
        case supportAndFeedbackRowTapped
    }

    @Dependency(\.credentialsManager)
    var credentialsManager

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none
            case .onTask:
                return .run { send in
                    let isImported = await MainActor.run { credentialsManager.isValidCredentialImported() }
                    await send(.credentialStatusChanged(isImported))
                    if isImported {
                        let summary = await MainActor.run { credentialsManager.accountSummary() }
                        await send(.accountSummaryChanged(summary))
                    }
                    for await event in credentialsManager.observe() {
                        switch event {
                        case .isCredentialImportedChanged(let imported):
                            await send(.credentialStatusChanged(imported))
                        case .accountSummaryChanged(let summary):
                            await send(.accountSummaryChanged(summary))
                        default:
                            break
                        }
                    }
                }
            case .credentialStatusChanged(let isImported):
                if isImported {
                    if case .signedOut = state.credentialState {
                        state.credentialState = .signedIn(.loading)
                    }
                    // Already .signedIn: preserve current plan status until summary arrives.
                } else {
                    state.credentialState = .signedOut
                }
                return .none
            case .accountSummaryChanged(let summary):
                if case .signedIn = state.credentialState {
                    state.credentialState = .signedIn(planStatus(from: summary))
                }
                return .none
            case .accountAndDevicesRowTapped,
                 .antiCensorshipRowTapped,
                 .appShortcutsRowTapped,
                 .legalRowTapped,
                 .logOutRowTapped,
                 .logsAndDataRowTapped,
                 .notificationsRowTapped,
                 .passphraseRowTapped,
                 .powerManagementRowTapped,
                 .quitNymVPNTapped,
                 .renewNowTapped,
                 .splitTunnelingRowTapped,
                 .supportAndFeedbackRowTapped:
                return .none
            }
        }
    }
}
