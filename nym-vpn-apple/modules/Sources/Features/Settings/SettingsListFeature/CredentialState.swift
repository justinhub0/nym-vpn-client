import ConnectionTypes
import Foundation

// MARK: - CredentialState

/// Whether the user has a valid credential and, if so, their plan's current status.
///
/// Combining sign-in state and plan status into a single enum makes the invalid
/// state of being signed-out yet having an active plan unrepresentable.
enum CredentialState: Equatable, Sendable {
    case signedOut
    case signedIn(PlanStatus)
}

// MARK: - PlanStatus

/// The status of a signed-in user's plan subscription.
enum PlanStatus: Equatable, Sendable {
    /// Account summary has not yet been fetched.
    case loading
    /// The plan is active with known expiry details.
    case active(ActivePlanInfo)
    /// Payment has been initiated but not confirmed.
    case pendingPayment
    /// The account exists but has no active plan.
    case noActivePlan
}

// MARK: - ActivePlanInfo

/// Details only available when a plan is active.
struct ActivePlanInfo: Equatable, Sendable {
    var validUntil: Date
    var renewsAutomatically: Bool
    /// Drives the colour of the account row subtitle.
    var urgency: PlanUrgency
}

// MARK: - PlanUrgency

/// The visual urgency of an active plan's remaining time.
enum PlanUrgency: Equatable, Sendable {
    case healthy    // green — plenty of time left
    case warning    // yellow — expiring within medium threshold
    case critical   // orange — expiring very soon
}

// MARK: - Mapping

/// Maps an optional `AccountSummary` to a `PlanStatus`.
///
/// This pure function is side-effect-free and straightforward to unit test.
func planStatus(from accountSummary: AccountSummary?) -> PlanStatus {
    guard let accountSummary else { return .loading }
    if accountSummary.subscription?.status == .pending {
        return .pendingPayment
    }
    guard accountSummary.isActive, let validUntil = accountSummary.validUntilDate else {
        return .noActivePlan
    }
    let urgency: PlanUrgency
    if accountSummary.isExpiringSoon {
        urgency = .critical
    } else if accountSummary.isExpiringWarning {
        urgency = .warning
    } else {
        urgency = .healthy
    }
    return .active(ActivePlanInfo(
        validUntil: validUntil,
        renewsAutomatically: accountSummary.isAutoRenewEnabled,
        urgency: urgency
    ))
}

/// Variant that treats a persistent fetch failure as `.pendingPayment` while the
/// summary is unknown — surfacing the legacy "Confirming payment" UX (NYM-1156).
///
/// Failure promotion only applies when no summary has been received. As soon as a
/// real summary arrives, `planStatus(from:)` is authoritative — a real
/// `.noActivePlan` is **not** masked by a stale failure flag.
func planStatus(from accountSummary: AccountSummary?, fetchFailed: Bool) -> PlanStatus {
    guard accountSummary == nil else { return planStatus(from: accountSummary) }
    return fetchFailed ? .pendingPayment : .loading
}
