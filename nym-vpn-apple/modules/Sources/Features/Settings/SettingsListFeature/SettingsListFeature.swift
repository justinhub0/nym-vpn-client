import ComposableArchitecture
import Components
import ConfigurationManagerClient
import ConnectionTypes
import CredentialsManagerClient
#if os(macOS)
import GRPCManagerClient
#endif

@Reducer
public struct SettingsListFeature {
    @ObservableState
    public struct State: Equatable {
        var accountSummaryFetchFailed: Bool = false
        @Presents var alert: NymAlertFeature.State?
        var appVersion: String
        var credentialState: CredentialState = .signedOut
        var daemonVersion: String?
        var isAirportingEnabled: Bool
        var isCredentialImported: Bool = false
        var isSantaClaus: Bool = false
        var isAppInSystemTrayEnabled: Bool
        var isIPv6SupportEnabled: Bool
        var isKillSwitchEnabled: Bool
        var isLANBypassEnabled: Bool
        var isLaunchAtStartupEnabled: Bool
        /// Plan status derived from the most recent `AccountSummary` (nil if none received yet).
        /// Stored instead of the raw `AccountSummary` because `AccountSummary` is not `Equatable`.
        var summaryPlanStatus: PlanStatus?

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
        case accountSummaryChanged(AccountSummary?)
        case accountSummaryFetchFailedChanged(Bool)
        case alert(PresentationAction<NymAlertFeature.Action>)
        case antiCensorshipRowTapped
        case appShortcutsRowTapped
        case appVersionTripleTapped
        case credentialStatusChanged(Bool)
        case daemonVersionChanged(String)
        case isSantaClausLoaded(Bool)
        case legalRowTapped
        case logoutConfirmed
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

    @Dependency(\.configurationManager)
    var configurationManager
    @Dependency(\.credentialsManager)
    var credentialsManager
#if os(macOS)
    @Dependency(\.grpcManager)
    var grpcManager
#endif
    @Dependency(\.uuid)
    var uuid

    public init() {}

    public var body: some ReducerOf<Self> {
        // swiftlint:disable:next closure_body_length
        CombineReducers {
            BindingReducer()
            // swiftlint:disable:next closure_body_length
            Reduce { state, action in
                switch action {
                case .binding:
                    return .none
                case .alert:
                    return .none
                case .onTask:
                    state.appVersion = configurationManager.appVersion()
                    state.isSantaClaus = configurationManager.isSantaClaus()
                    // swiftlint:disable:next closure_body_length
                    return .run { send in
                        let isImported = await MainActor.run { credentialsManager.isValidCredentialImported() }
                        await send(.credentialStatusChanged(isImported))
                        if isImported {
                            let summary = await MainActor.run { credentialsManager.accountSummary() }
                            await send(.accountSummaryChanged(summary))
                        }
                        let fetchFailed = await MainActor.run { credentialsManager.accountSummaryFetchFailed() }
                        await send(.accountSummaryFetchFailedChanged(fetchFailed))
#if os(macOS)
                        try? await grpcManager.version()
#endif
                        await withTaskGroup(of: Void.self) { group in
                            group.addTask {
                                for await event in credentialsManager.observe() {
                                    switch event {
                                    case .isCredentialImportedChanged(let imported):
                                        await send(.credentialStatusChanged(imported))
                                    case .accountSummaryChanged(let summary):
                                        await send(.accountSummaryChanged(summary))
                                    case .accountSummaryFetchFailedChanged(let failed):
                                        await send(.accountSummaryFetchFailedChanged(failed))
                                    default:
                                        break
                                    }
                                }
                            }
#if os(macOS)
                            group.addTask {
                                for await event in grpcManager.observe() {
                                    switch event {
                                    case .daemonVersionChanged(let version):
                                        await send(.daemonVersionChanged(version))
                                    default:
                                        break
                                    }
                                }
                            }
#endif
                        }
                    }
                case .credentialStatusChanged(let isImported):
                    state.isCredentialImported = isImported
                    if !isImported {
                        state.summaryPlanStatus = nil
                        state.accountSummaryFetchFailed = false
                    }
                    state.credentialState = Self.deriveCredentialState(
                        isImported: state.isCredentialImported,
                        summaryPlanStatus: state.summaryPlanStatus,
                        fetchFailed: state.accountSummaryFetchFailed
                    )
                    return .none
                case .accountSummaryChanged(let summary):
                    state.summaryPlanStatus = summary.map { planStatus(from: $0) }
                    state.credentialState = Self.deriveCredentialState(
                        isImported: state.isCredentialImported,
                        summaryPlanStatus: state.summaryPlanStatus,
                        fetchFailed: state.accountSummaryFetchFailed
                    )
                    return .none
                case .accountSummaryFetchFailedChanged(let failed):
                    state.accountSummaryFetchFailed = failed
                    state.credentialState = Self.deriveCredentialState(
                        isImported: state.isCredentialImported,
                        summaryPlanStatus: state.summaryPlanStatus,
                        fetchFailed: state.accountSummaryFetchFailed
                    )
                    return .none
                case .appVersionTripleTapped:
                    return .none
                case .daemonVersionChanged(let version):
                    state.daemonVersion = version
                    return .none
                case let .isSantaClausLoaded(isSantaClaus):
                    state.isSantaClaus = isSantaClaus
                    return .none
                case .logOutRowTapped:
                    state.alert = NymAlertFeature.State(
                        id: uuid(),
                        style: .warning,
                        title: "settings.logoutTitle".localizedString,
                        message: "settings.logoutSubtitle".localizedString,
                        cancelTitle: "cancel".localizedString,
                        confirmTitle: "settings.logout".localizedString
                    )
                    return .none
                case .logoutConfirmed:
                    return .run { _ in
                        try await credentialsManager.removeCredential()
                    }
                case .accountAndDevicesRowTapped,
                     .antiCensorshipRowTapped,
                     .appShortcutsRowTapped,
                     .legalRowTapped,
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
        .ifLet(\.$alert, action: \.alert) {
            NymAlertFeature()
        }
    }

    /// Derives the visible `CredentialState` from the inputs that influence it. Pure helper so
    /// every event handler can re-derive without worrying about action ordering.
    ///
    /// `summaryPlanStatus` (when non-nil) wins over `fetchFailed` so a real `.noActivePlan`
    /// is never masked by a stale failure flag.
    private static func deriveCredentialState(
        isImported: Bool,
        summaryPlanStatus: PlanStatus?,
        fetchFailed: Bool
    ) -> CredentialState {
        guard isImported else { return .signedOut }
        if let summaryPlanStatus { return .signedIn(summaryPlanStatus) }
        return .signedIn(fetchFailed ? .pendingPayment : .loading)
    }
}
