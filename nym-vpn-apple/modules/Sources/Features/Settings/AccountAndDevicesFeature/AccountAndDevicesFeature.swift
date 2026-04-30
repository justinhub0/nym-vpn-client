import Components
import ComposableArchitecture
import ConnectionTypes
import Foundation

// MARK: - Domain models

/// The full account state for the Account & Devices screen.
///
/// Bandwidth data and expiry details only exist for an active plan,
/// so they live inside the `.active` case — making it impossible to
/// show a bandwidth bar for an inactive plan.
public enum AccountStatus: Equatable, Sendable {
    case loading
    case noActivePlan
    case pendingPayment
    case active(ActiveAccount)
}

/// All details available when a plan is active.
public struct ActiveAccount: Equatable, Sendable {
    var validUntil: Date
    var urgency: PlanUrgency
    var trafficUsedGb: Int?
    var trafficLimitGb: Int?
    var trafficResetDate: Date?
    var renewsAutomatically: Bool
}

/// The visual urgency of an active plan's remaining time.
///
/// Defined independently from `SettingsListFeature.PlanUrgency`; the small
/// duplication is intentional — features don't depend on each other.
public enum PlanUrgency: Equatable, Sendable {
    case healthy    // green
    case warning    // yellow
    case critical   // orange
}

// MARK: - Reducer

@Reducer
public struct AccountAndDevicesFeature {
    @ObservableState
    public struct State: Equatable {
        var accountStatus: AccountStatus = .loading
        var isLinked: Bool = false
        public var accountIdentifier: String?
        public var deviceIdentifier: String?
        @Presents var alert: NymAlertFeature.State?

        public init() {}

        /// Initialise state from an ``AccountSummary`` provided by an ancestor feature.
        /// The ancestor (``AppFeature``) is responsible for observing the shared
        /// credentials stream and passing updated values here.
        public init(
            accountSummary: AccountSummary?,
            accountIdentifier: String?,
            deviceIdentifier: String?
        ) {
            self.accountStatus = AccountStatus(from: accountSummary)
            self.isLinked = accountSummary?.isLinked ?? false
            self.accountIdentifier = accountIdentifier
            self.deviceIdentifier = deviceIdentifier
        }

        /// Update the data fields without disturbing presented children (e.g. an open alert).
        public mutating func apply(
            accountSummary: AccountSummary?,
            accountIdentifier: String?,
            deviceIdentifier: String?
        ) {
            self.accountStatus = AccountStatus(from: accountSummary)
            self.isLinked = accountSummary?.isLinked ?? false
            self.accountIdentifier = accountIdentifier
            self.deviceIdentifier = deviceIdentifier
        }
    }

    public enum Action {
        case onTask
        case navigateBackTapped
        case manageAccountTapped
        case linkAccountTapped
        case logoutButtonTapped
        case renewNowTapped
        case alert(PresentationAction<NymAlertFeature.Action>)
        case logoutConfirmed
    }

    @Dependency(\.dismiss)
    var dismiss

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onTask:
                return .none
            case .navigateBackTapped:
                return .run { _ in await dismiss() }
            case .manageAccountTapped, .linkAccountTapped, .renewNowTapped:
                return .none
            case .logoutButtonTapped:
                state.alert = NymAlertFeature.State(
                    style: .warning,
                    title: "settings.logoutTitle".localizedString,
                    message: "settings.logoutSubtitle".localizedString,
                    cancelTitle: "cancel".localizedString,
                    confirmTitle: "settings.logout".localizedString
                )
                return .none
            case .alert:
                return .none
            case .logoutConfirmed:
                return .none
            }
        }
        .ifLet(\.$alert, action: \.alert) {
            NymAlertFeature()
        }
    }
}

// MARK: - AccountStatus mapping

private extension AccountStatus {
    /// Maps a raw `AccountSummary` from the credentials layer to this feature's domain model.
    init(from summary: AccountSummary?) {
        guard let summary else { self = .loading; return }
        if summary.subscription?.status == .pending {
            self = .pendingPayment
            return
        }
        guard summary.isActive, let validUntil = summary.validUntilDate else {
            self = .noActivePlan
            return
        }
        let urgency: PlanUrgency
        if summary.isExpiringSoon {
            urgency = .critical
        } else if summary.isExpiringWarning {
            urgency = .warning
        } else {
            urgency = .healthy
        }
        self = .active(ActiveAccount(
            validUntil: validUntil,
            urgency: urgency,
            trafficUsedGb: summary.trafficUsedGb,
            trafficLimitGb: summary.trafficLimitGb,
            trafficResetDate: summary.trafficResetDate,
            renewsAutomatically: summary.isAutoRenewEnabled
        ))
    }
}
