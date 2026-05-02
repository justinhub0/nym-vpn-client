import Components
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
    @Test("logOutRowTapped presents confirmation alert")
    func logOutRowTappedPresentsAlert() async {
        let store = TestStore(initialState: SettingsListFeature.State()) {
            SettingsListFeature()
        } withDependencies: {
            $0.uuid = .incrementing
        }

        await store.send(.logOutRowTapped) {
            $0.alert = NymAlertFeature.State(
                id: UUID(0),
                style: .warning,
                title: "settings.logoutTitle".localizedString,
                message: "settings.logoutSubtitle".localizedString,
                cancelTitle: "cancel".localizedString,
                confirmTitle: "settings.logout".localizedString
            )
        }
    }

    @Test("alert dismiss clears the alert")
    func alertDismissClearsAlert() async {
        var initialState = SettingsListFeature.State()
        initialState.alert = NymAlertFeature.State(
            id: UUID(0),
            style: .warning,
            title: "settings.logoutTitle".localizedString,
            message: "settings.logoutSubtitle".localizedString,
            cancelTitle: "cancel".localizedString,
            confirmTitle: "settings.logout".localizedString
        )
        let store = TestStore(initialState: initialState) {
            SettingsListFeature()
        }

        await store.send(.alert(.dismiss)) {
            $0.alert = nil
        }
    }

    @Test("logoutConfirmed calls removeCredential")
    func logoutConfirmedCallsRemoveCredential() async {
        var removedCredential = false
        let store = TestStore(initialState: SettingsListFeature.State()) {
            SettingsListFeature()
        } withDependencies: {
            $0.credentialsManager.removeCredential = { removedCredential = true }
        }

        await store.send(.logoutConfirmed)
        #expect(removedCredential)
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
