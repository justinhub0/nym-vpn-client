import Components
import ComposableArchitecture
import ConnectionTypes
import Foundation
import Testing

@testable import AccountAndDevicesFeature

@MainActor
@Suite("AccountAndDevicesFeature — fetch failure surfaces .pendingPayment")
struct AccountAndDevicesFeatureTests {
    @Test("init with no summary and fetchFailed=true yields .pendingPayment")
    func initFetchFailed() {
        let state = AccountAndDevicesFeature.State(
            accountSummary: nil,
            accountIdentifier: nil,
            deviceIdentifier: nil,
            accountSummaryFetchFailed: true
        )
        #expect(state.accountStatus == .pendingPayment)
    }

    @Test("init with no summary and fetchFailed=false yields .loading")
    func initLoading() {
        let state = AccountAndDevicesFeature.State(
            accountSummary: nil,
            accountIdentifier: nil,
            deviceIdentifier: nil,
            accountSummaryFetchFailed: false
        )
        #expect(state.accountStatus == .loading)
    }

    @Test("a real .noActivePlan summary wins over fetchFailed=true (regression for critique #1)")
    func realSummaryWinsOverFailure() {
        let summary = TestFactory.accountSummary(isActive: false)
        let state = AccountAndDevicesFeature.State(
            accountSummary: summary,
            accountIdentifier: nil,
            deviceIdentifier: nil,
            accountSummaryFetchFailed: true
        )
        #expect(state.accountStatus == .noActivePlan)
    }

    @Test("apply with fetchFailed=true on existing state transitions to .pendingPayment")
    func applyTransitionsToPending() {
        var state = AccountAndDevicesFeature.State()
        state.apply(
            accountSummary: nil,
            accountIdentifier: nil,
            deviceIdentifier: nil,
            accountSummaryFetchFailed: true
        )
        #expect(state.accountStatus == .pendingPayment)
    }

    @Test("apply with real summary clears the .pendingPayment promotion")
    func applyClearsFailurePromotion() {
        var state = AccountAndDevicesFeature.State()
        state.apply(
            accountSummary: nil,
            accountIdentifier: nil,
            deviceIdentifier: nil,
            accountSummaryFetchFailed: true
        )
        #expect(state.accountStatus == .pendingPayment)

        let summary = TestFactory.accountSummary(isActive: false)
        state.apply(
            accountSummary: summary,
            accountIdentifier: nil,
            deviceIdentifier: nil,
            accountSummaryFetchFailed: true
        )
        #expect(state.accountStatus == .noActivePlan)
    }

    @Test("a pending subscription summary maps to .pendingPayment")
    func pendingSummaryMaps() {
        let summary = TestFactory.accountSummary(isActive: false, status: .pending)
        let state = AccountAndDevicesFeature.State(
            accountSummary: summary,
            accountIdentifier: nil,
            deviceIdentifier: nil
        )
        #expect(state.accountStatus == .pendingPayment)
    }

    @Test("identifierCopied sets a confirmation snackbar with the localized title")
    func identifierCopiedShowsSnackbar() async {
        let store = TestStore(initialState: AccountAndDevicesFeature.State()) {
            AccountAndDevicesFeature()
        } withDependencies: {
            $0.uuid = .incrementing
        }

        await store.send(.identifierCopied) {
            $0.snackbar = NymSnackbarFeature.State(
                id: UUID(0),
                style: .confirmation,
                title: "settings.copiedToPasteboard".localizedString
            )
        }
    }

    @Test("snackbar dismiss clears state")
    func snackbarDismissClearsState() async {
        var initialState = AccountAndDevicesFeature.State()
        initialState.snackbar = NymSnackbarFeature.State(
            id: UUID(0),
            style: .confirmation,
            title: "settings.copiedToPasteboard".localizedString
        )
        let store = TestStore(initialState: initialState) {
            AccountAndDevicesFeature()
        }

        await store.send(.snackbar(.dismiss)) {
            $0.snackbar = nil
        }
    }

    @Test("apply preserves a presented snackbar")
    func applyPreservesSnackbar() {
        var state = AccountAndDevicesFeature.State()
        state.snackbar = NymSnackbarFeature.State(
            id: UUID(0),
            style: .confirmation,
            title: "settings.copiedToPasteboard".localizedString
        )
        state.apply(
            accountSummary: nil,
            accountIdentifier: "acct",
            deviceIdentifier: "dev",
            accountSummaryFetchFailed: true
        )
        #expect(state.snackbar?.id == UUID(0))
        #expect(state.snackbar?.title == "settings.copiedToPasteboard".localizedString)
    }
    @Test("logoutConfirmed calls removeCredential")
    func logoutConfirmedCallsRemoveCredential() async {
        var removedCredential = false
        let store = TestStore(initialState: AccountAndDevicesFeature.State()) {
            AccountAndDevicesFeature()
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
