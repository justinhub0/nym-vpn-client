import ComposableArchitecture
import ConnectionTypes
import Foundation
import Testing

@testable import SettingsListFeature

@MainActor
@Suite("SettingsListFeature — fetch failure surfaces .pendingPayment")
struct SettingsListFeatureTests {
    @Test("fetchFailed=true with no summary while imported yields .signedIn(.pendingPayment)")
    func fetchFailedNoSummary() async {
        let store = TestStore(initialState: SettingsListFeature.State()) {
            SettingsListFeature()
        }

        await store.send(.credentialStatusChanged(true)) {
            $0.isCredentialImported = true
            $0.credentialState = .signedIn(.loading)
        }
        await store.send(.accountSummaryFetchFailedChanged(true)) {
            $0.accountSummaryFetchFailed = true
            $0.credentialState = .signedIn(.pendingPayment)
        }
    }

    @Test("fetchFailed=true ordered before credentialStatusChanged still resolves to .pendingPayment")
    func raceOrderFailedBeforeImport() async {
        let store = TestStore(initialState: SettingsListFeature.State()) {
            SettingsListFeature()
        }

        await store.send(.accountSummaryFetchFailedChanged(true)) {
            $0.accountSummaryFetchFailed = true
        }
        await store.send(.credentialStatusChanged(true)) {
            $0.isCredentialImported = true
            $0.credentialState = .signedIn(.pendingPayment)
        }
    }

    @Test("a real .noActivePlan summary wins over a stale fetchFailed=true (regression for critique #1)")
    func realSummaryWinsOverStaleFailure() async {
        let store = TestStore(initialState: SettingsListFeature.State()) {
            SettingsListFeature()
        }

        await store.send(.credentialStatusChanged(true)) {
            $0.isCredentialImported = true
            $0.credentialState = .signedIn(.loading)
        }
        await store.send(.accountSummaryFetchFailedChanged(true)) {
            $0.accountSummaryFetchFailed = true
            $0.credentialState = .signedIn(.pendingPayment)
        }
        let summary = TestFactory.accountSummary(isActive: false)
        await store.send(.accountSummaryChanged(summary)) {
            $0.summaryPlanStatus = .noActivePlan
            $0.credentialState = .signedIn(.noActivePlan)
        }
        // The flag finally clears; state should remain .noActivePlan.
        await store.send(.accountSummaryFetchFailedChanged(false)) {
            $0.accountSummaryFetchFailed = false
        }
    }

    @Test("a pending subscription summary maps to .pendingPayment regardless of failure flag")
    func pendingSummaryMapsCorrectly() async {
        let store = TestStore(initialState: SettingsListFeature.State()) {
            SettingsListFeature()
        }

        await store.send(.credentialStatusChanged(true)) {
            $0.isCredentialImported = true
            $0.credentialState = .signedIn(.loading)
        }
        let summary = TestFactory.accountSummary(isActive: false, status: .pending)
        await store.send(.accountSummaryChanged(summary)) {
            $0.summaryPlanStatus = .pendingPayment
            $0.credentialState = .signedIn(.pendingPayment)
        }
    }

    @Test("signing out clears summary and fetchFailed flag")
    func signOutClearsState() async {
        let store = TestStore(initialState: SettingsListFeature.State()) {
            SettingsListFeature()
        }

        await store.send(.credentialStatusChanged(true)) {
            $0.isCredentialImported = true
            $0.credentialState = .signedIn(.loading)
        }
        await store.send(.accountSummaryFetchFailedChanged(true)) {
            $0.accountSummaryFetchFailed = true
            $0.credentialState = .signedIn(.pendingPayment)
        }
        let summary = TestFactory.accountSummary(isActive: false)
        await store.send(.accountSummaryChanged(summary)) {
            $0.summaryPlanStatus = .noActivePlan
            $0.credentialState = .signedIn(.noActivePlan)
        }
        await store.send(.credentialStatusChanged(false)) {
            $0.isCredentialImported = false
            $0.summaryPlanStatus = nil
            $0.accountSummaryFetchFailed = false
            $0.credentialState = .signedOut
        }
    }
}

// MARK: - Test factory

private enum TestFactory {
    static func accountSummary(
        isActive: Bool,
        status: VpnSubscriptionStatus = .active
    ) -> AccountSummary {
        AccountSummary(
            validUntilDate: nil,
            trafficUsedGb: nil,
            trafficLimitGb: nil,
            trafficResetDate: nil,
            accountAddress: "addr",
            cannonicalAccountAddress: nil,
            accountAuthMethod: [],
            isLinked: true,
            isActive: isActive,
            isAutoRenewEnabled: false,
            subscription: Subscription(
                status: status,
                subscription: VpnSubscription(
                    createdOnUtc: nil,
                    lastUpdatedUtc: nil,
                    id: "id",
                    validUntilDate: Date(timeIntervalSince1970: 0),
                    validFromDate: Date(timeIntervalSince1970: 0),
                    status: "any",
                    kind: .oneMonth,
                    isRecurring: false
                )
            )
        )
    }
}
