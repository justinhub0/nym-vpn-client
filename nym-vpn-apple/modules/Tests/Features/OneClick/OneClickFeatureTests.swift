import ComposableArchitecture
import ConnectionTypes
import Foundation
import Sharing
import Testing
import TunnelStatus

@testable import OneClickFeature

@MainActor
@Suite("OneClickFeature")
struct OneClickFeatureTests {
    // MARK: - Display mode transitions

    @Test("upCaretTapped advances oneClick → powerUser → nerd, pushing one config update each step")
    func upCaretAdvances() async {
        let updates = LockIsolated<[ConnectionConfig]>([])
        let base = makeConfig()

        let store = await makeStore(
            initialState: .init(displayMode: .oneClick, connectionConfig: base),
            updates: updates
        )

        await store.send(.upCaretTapped) {
            $0.$displayMode.withLock { $0 = .powerUser }
            $0.connectionConfig?.gatewaySelectionAlgorithmConfig =
                .init(enableGeoLocation: true, algorithm: .autoEntryExplicitExit)
        }

        await store.send(.upCaretTapped) {
            $0.$displayMode.withLock { $0 = .nerd }
            $0.connectionConfig?.gatewaySelectionAlgorithmConfig =
                .init(enableGeoLocation: false, algorithm: .explicit)
        }

        await store.send(.upCaretTapped) // already at nerd → no-op

        await store.finish()

        #expect(updates.value.count == 2)
        #expect(updates.value[0].gatewaySelectionAlgorithmConfig.algorithm == .autoEntryExplicitExit)
        #expect(updates.value[0].gatewaySelectionAlgorithmConfig.enableGeoLocation == true)
        #expect(updates.value[1].gatewaySelectionAlgorithmConfig.algorithm == .explicit)
        #expect(updates.value[1].gatewaySelectionAlgorithmConfig.enableGeoLocation == false)
    }

    @Test("downCaretTapped descends nerd → powerUser → oneClick and forces speedMode .fast")
    func downCaretDescendsAndForcesFast() async {
        let updates = LockIsolated<[ConnectionConfig]>([])
        var base = makeConfig()
        base.enableTwoHop = false
        base.gatewaySelectionAlgorithmConfig =
            .init(enableGeoLocation: false, algorithm: .explicit)

        let store = await makeStore(
            initialState: .init(
                displayMode: .nerd,
                speedMode: .anonymous,
                connectionConfig: base
            ),
            updates: updates
        )

        await store.send(.downCaretTapped) {
            $0.$displayMode.withLock { $0 = .powerUser }
            $0.connectionConfig?.gatewaySelectionAlgorithmConfig =
                .init(enableGeoLocation: true, algorithm: .autoEntryExplicitExit)
        }

        await store.send(.downCaretTapped) {
            $0.$displayMode.withLock { $0 = .oneClick }
            $0.$speedMode.withLock { $0 = .fast }
            $0.connectionConfig?.gatewaySelectionAlgorithmConfig =
                .init(enableGeoLocation: true, algorithm: .auto)
            $0.connectionConfig?.enableTwoHop = true
        }

        await store.finish()

        #expect(updates.value.count == 2)
        let last = updates.value[1]
        #expect(last.gatewaySelectionAlgorithmConfig.algorithm == .auto)
        #expect(last.enableTwoHop == true)
    }

    // MARK: - Speed mode

    @Test("speedModeChanged toggles enableTwoHop atomically")
    func speedModeTogglesTwoHop() async {
        let updates = LockIsolated<[ConnectionConfig]>([])
        var base = makeConfig() // enableTwoHop = true
        // Pre-align the algorithm with the .powerUser displayMode so the only
        // diff produced by pushConfig is `enableTwoHop`.
        base.gatewaySelectionAlgorithmConfig =
            .init(enableGeoLocation: true, algorithm: .autoEntryExplicitExit)

        let store = await makeStore(
            initialState: .init(displayMode: .powerUser, connectionConfig: base),
            updates: updates
        )

        await store.send(.speedModeChanged(.anonymous)) {
            $0.$speedMode.withLock { $0 = .anonymous }
            $0.connectionConfig?.enableTwoHop = false
        }

        // Idempotent: same mode should not push another update.
        await store.send(.speedModeChanged(.anonymous))

        await store.finish()

        #expect(updates.value.count == 1)
        #expect(updates.value[0].enableTwoHop == false)
    }

    // MARK: - Observed events

    @Test("observed tunnelStatus events update connectState")
    func tunnelStatusFlowsToConnectState() async {
        let store = await makeStore(
            initialState: .init(displayMode: .oneClick),
            updates: LockIsolated([])
        )

        await store.send(.observe(.tunnelStatus(.connecting))) {
            $0.connectState = .connecting
        }
        await store.send(.observe(.tunnelStatus(.connected))) {
            $0.connectState = .connected
        }
        await store.send(.observe(.tunnelStatus(.disconnected))) {
            $0.connectState = .disconnected
        }

        await store.finish()
    }

    @Test("observed configChanged updates the cached snapshot")
    func observedConfigUpdatesSnapshot() async {
        let store = await makeStore(
            initialState: .init(displayMode: .oneClick),
            updates: LockIsolated([])
        )

        let new = makeConfig()
        await store.send(.observe(.connectionConfig(new))) {
            $0.connectionConfig = new
        }

        await store.finish()
    }

    // MARK: - Persistence

    @Test("displayMode persists across a simulated relaunch")
    func displayModePersistsAcrossRelaunch() async {
        let suite = makeSuite()

        // Session 1: write via the reducer using the persisted Shared.
        await withDependencies {
            $0.defaultAppStorage = suite
            $0.connectionManager.updateConnectionConfig = { _, _ in }
            $0.connectionManager.observe = { .never }
            $0.connectionManager.tunnelStatus = { .unknown }
            $0.connectionManager.connectionConfig = { nil }
            $0.connectionManager.connectionInfoData = { nil }
        } operation: {
            @Shared(.oneClickDisplayMode) var displayMode
            let store = TestStore(
                initialState: OneClickFeature.State(
                    displayMode: $displayMode,
                    connectionConfig: makeConfig()
                )
            ) {
                OneClickFeature()
            }
            await store.send(.upCaretTapped) {
                $0.$displayMode.withLock { $0 = .powerUser }
                $0.connectionConfig?.gatewaySelectionAlgorithmConfig =
                    .init(enableGeoLocation: true, algorithm: .autoEntryExplicitExit)
            }
            await store.finish()
        }

        // Session 2: a fresh @Shared bound to the same suite reads the value.
        await withDependencies {
            $0.defaultAppStorage = suite
        } operation: {
            @Shared(.oneClickDisplayMode) var displayMode
            #expect(displayMode == .powerUser)
        }
    }
}

// MARK: - Helpers

@MainActor
private func makeStore(
    initialState: OneClickFeature.State,
    updates: LockIsolated<[ConnectionConfig]>
) async -> TestStore<OneClickFeature.State, OneClickFeature.Action> {
    withDependencies {
        $0.defaultAppStorage = makeSuite()
        $0.connectionManager.updateConnectionConfig = { cfg, _ in
            updates.withValue { $0.append(cfg) }
        }
        $0.connectionManager.observe = { .never }
        $0.connectionManager.tunnelStatus = { .disconnected }
        $0.connectionManager.connectionConfig = { nil }
        $0.connectionManager.connectionInfoData = { nil }
    } operation: {
        TestStore(initialState: initialState) {
            OneClickFeature()
        }
    }
}

private func makeSuite() -> UserDefaults {
    let name = "OneClickFeatureTests-\(UUID().uuidString)"
    let suite = UserDefaults(suiteName: name)!
    suite.removePersistentDomain(forName: name)
    return suite
}

private func makeConfig() -> ConnectionConfig {
    ConnectionConfig(
        entry: .country("CH"),
        exit: .country("CH"),
        dns: nil,
        allowLan: false,
        disableIpv6: false,
        enableTwoHop: true,
        enableBridges: false,
        enableLewes: false,
        enableAdBlocking: false,
        netstack: false,
        residentialExit: false,
        mixnetTuningConfig: MixnetTuningConfig(
            backgroundTraffic: .ms200,
            continuousTraffic: .ms20,
            dissablePoissonRate: false
        ),
        splitTunnelConfig: SplitTunnelConfig(),
        gatewaySelectionAlgorithmConfig: GatewaySelectionAlgorithmConfig(
            enableGeoLocation: true,
            algorithm: .auto
        )
    )
}
