import ComposableArchitecture

@Reducer
public struct SettingsListFeature {
    @ObservableState
    public struct State: Equatable {
        var appVersion: String
        var daemonVersion: String?
        var isAirportingEnabled: Bool
        var isAppInSystemTrayEnabled: Bool
        var isIPv6SupportEnabled: Bool
        var isKillSwitchEnabled: Bool
        var isLANBypassEnabled: Bool
        var isLaunchAtStartupEnabled: Bool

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
        case legalRowTapped
        case logOutRowTapped
        case logsAndDataRowTapped
        case notificationsRowTapped
        case passphraseRowTapped
        case powerManagementRowTapped
        case quitNymVPNTapped
        case splitTunnelingRowTapped
        case supportAndFeedbackRowTapped
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { _, action in
            switch action {
            case .binding:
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
                 .splitTunnelingRowTapped,
                 .supportAndFeedbackRowTapped:
                return .none
            }
        }
    }
}
