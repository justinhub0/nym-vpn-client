import Components
import ComposableArchitecture
import Foundation
import Testing
import TunnelStatus

@testable import ConnectionStatusFeature

@MainActor
@Suite("ConnectionStatusFeature")
struct ConnectionStatusFeatureTests {
    // MARK: - Initial snapshot

    @Test("task seeds state from connectionManager getters and snaps displayed step mid-connect")
    func taskSeedsState() async {
        let store = await makeStore(
            initialState: ConnectionStatusFeature.State(),
            tunnelStatus: .connecting,
            tunnelConnectingState: .selectingGateways,
            lastError: NSError(domain: "x", code: 1)
        )

        let task = await store.send(.task) {
            $0.status = .connecting
            $0.lastConnectingStep = .selectingGateways
            $0.lastDisplayedStep = .choosingBestServers
            $0.hasFailure = true
            $0.lastErrorMessage = NSError(domain: "x", code: 1).localizedDescription
        }
        await task.cancel()
    }

    // MARK: - Event folding

    @Test("tunnelStatusChanged → connecting from disconnected starts a fresh sweep")
    func connectingClearsFailureAndResetsDisplayed() async {
        let store = await makeStore(
            initialState: ConnectionStatusFeature.State(
                hasFailure: true,
                lastDisplayedStep: .establishingConnection,
                status: .disconnected
            )
        )

        await store.send(.observe(.tunnelStatus(.connecting))) {
            $0.hasFailure = false
            $0.lastDisplayedStep = nil
            $0.status = .connecting
        }
        await store.receive(\.delegate.connectionStarted)
        // Drain the scheduled queue tick.
        await store.send(.observe(.tunnelStatus(.disconnected))) {
            $0.status = .disconnected
        }
    }

    @Test("tunnelConnectingStateChanged is recorded but does not skip displayed step")
    func recordsConnectingStep() async {
        let store = await makeStore(
            initialState: ConnectionStatusFeature.State(status: .connecting)
        )

        await store.send(.observe(.tunnelConnectingState(.refreshingGateways))) {
            $0.lastConnectingStep = .refreshingGateways
        }
        // Effect schedules a queued tick; cancel rather than wait.
        await store.send(.observe(.tunnelStatus(.disconnected))) {
            $0.lastConnectingStep = nil
            $0.status = .disconnected
        }
    }

    @Test("lastErrorChanged stores lastErrorMessage")
    func lastErrorStoresMessage() async {
        let store = await makeStore(initialState: ConnectionStatusFeature.State())
        let err = NSError(domain: "Test", code: 42, userInfo: [NSLocalizedDescriptionKey: "Gateway not found"])

        await store.send(.observe(.lastError(err))) {
            $0.hasFailure = true
            $0.lastErrorMessage = "Gateway not found"
        }
        await store.send(.observe(.lastError(nil))) {
            $0.hasFailure = false
            $0.lastErrorMessage = nil
        }
    }

    @Test("lastErrorChanged toggles hasFailure")
    func lastErrorTogglesFailure() async {
        let store = await makeStore(initialState: ConnectionStatusFeature.State())
        let err = NSError(domain: "x", code: 7)

        await store.send(.observe(.lastError(err))) {
            $0.hasFailure = true
            $0.lastErrorMessage = err.localizedDescription
        }
        await store.send(.observe(.lastError(nil))) {
            $0.hasFailure = false
            $0.lastErrorMessage = nil
        }
    }

    @Test("setMode updates the queue clock duration")
    func setModeUpdates() async {
        let store = await makeStore(initialState: ConnectionStatusFeature.State())
        await store.send(.setMode(.anonymous)) {
            $0.mode = .anonymous
        }
    }

    // MARK: - Queueing

    @Test("rapid skip-ahead sweeps each ring sequentially on the clock")
    func skipAheadSweepsSequentially() async {
        let clock = TestClock()
        let store = await makeStore(
            initialState: ConnectionStatusFeature.State(
                mode: .fast,
                status: .connecting
            ),
            clock: clock
        )

        // Backend jumps straight to step 6 (connectingTunnel).
        await store.send(.observe(.tunnelConnectingState(.connectingTunnel))) {
            $0.lastConnectingStep = .connectingTunnel
        }

        // Each 800ms tick pops one step toward target.
        await clock.advance(by: .milliseconds(800))
        await store.receive(\.advanceDisplayedStep) {
            $0.lastDisplayedStep = .initializingNym
        }
        await clock.advance(by: .milliseconds(800))
        await store.receive(\.advanceDisplayedStep) {
            $0.lastDisplayedStep = .authenticatingAccount
        }
        await clock.advance(by: .milliseconds(800))
        await store.receive(\.advanceDisplayedStep) {
            $0.lastDisplayedStep = .updatingServerList
        }
        await clock.advance(by: .milliseconds(800))
        await store.receive(\.advanceDisplayedStep) {
            $0.lastDisplayedStep = .choosingBestServers
        }
        await clock.advance(by: .milliseconds(800))
        await store.receive(\.advanceDisplayedStep) {
            $0.lastDisplayedStep = .registeringWithServers
        }
        await clock.advance(by: .milliseconds(800))
        await store.receive(\.advanceDisplayedStep) {
            $0.lastDisplayedStep = .establishingConnection
        }
        // Caught up — no further ticks should be scheduled.
    }

    @Test("connected drains queue and snaps to establishingConnection")
    func connectedDrainsQueue() async {
        let clock = TestClock()
        let store = await makeStore(
            initialState: ConnectionStatusFeature.State(
                lastConnectingStep: .selectingGateways,
                lastDisplayedStep: .initializingNym,
                mode: .fast,
                status: .connecting
            ),
            clock: clock
        )

        await store.send(.observe(.tunnelStatus(.connected))) {
            $0.lastDisplayedStep = .establishingConnection
            $0.status = .connected
        }
    }

    @Test("disconnected resets queue and clears displayed/connecting steps")
    func disconnectedResetsQueue() async {
        let clock = TestClock()
        let store = await makeStore(
            initialState: ConnectionStatusFeature.State(
                lastConnectingStep: .selectingGateways,
                lastDisplayedStep: .updatingServerList,
                mode: .fast,
                status: .connecting
            ),
            clock: clock
        )

        await store.send(.observe(.tunnelStatus(.disconnected))) {
            $0.lastConnectingStep = nil
            $0.lastDisplayedStep = nil
            $0.status = .disconnected
        }
    }

    @Test("error freezes the queue without mutating displayed step")
    func errorFreezesQueue() async {
        let clock = TestClock()
        let store = await makeStore(
            initialState: ConnectionStatusFeature.State(
                lastConnectingStep: .registeringWithGateways,
                lastDisplayedStep: .updatingServerList,
                mode: .fast,
                status: .connecting
            ),
            clock: clock
        )

        await store.send(.observe(.tunnelStatus(.error))) {
            $0.status = .error
        }
        await store.receive(\.delegate.connectionFailed)
    }

    @Test("tunnelStatus(.error) fires delegate(.connectionFailed) with lastErrorMessage")
    func errorFiresConnectionFailedDelegate() async {
        let clock = TestClock()
        let store = await makeStore(
            initialState: ConnectionStatusFeature.State(
                lastErrorMessage: "Gateway not available",
                mode: .fast,
                status: .connecting
            ),
            clock: clock
        )

        await store.send(.observe(.tunnelStatus(.error))) {
            $0.status = .error
        }
        await store.receive(\.delegate.connectionFailed)
    }

    @Test("fresh tunnelStatus(.connecting) fires delegate(.connectionStarted)")
    func freshConnectingFiresConnectionStartedDelegate() async {
        let store = await makeStore(
            initialState: ConnectionStatusFeature.State(
                hasFailure: true,
                lastDisplayedStep: .establishingConnection,
                status: .disconnected
            )
        )

        await store.send(.observe(.tunnelStatus(.connecting))) {
            $0.hasFailure = false
            $0.lastDisplayedStep = nil
            $0.status = .connecting
        }
        await store.receive(\.delegate.connectionStarted)
        // Drain the scheduled queue.
        await store.send(.observe(.tunnelStatus(.disconnected))) {
            $0.status = .disconnected
        }
    }

    // MARK: - Derived ArcProgressState

    @Test("derived state mapping covers every TunnelStatus + step")
    func arcProgressStateMapping() {
        // disconnected
        var s = ConnectionStatusFeature.State(status: .disconnected)
        #expect(s.arcProgressState == .disconnected)

        // disconnected with sticky failure → failed
        s.hasFailure = true
        #expect(s.arcProgressState == .failed)

        // connected
        s = ConnectionStatusFeature.State(status: .connected)
        #expect(s.arcProgressState == .connected)

        // error
        s = ConnectionStatusFeature.State(status: .error)
        #expect(s.arcProgressState == .failed)

        // disconnecting
        s = ConnectionStatusFeature.State(status: .disconnecting)
        #expect(s.arcProgressState == .canceling)

        // connecting reflects displayed step (queue), with .initializingNym fallback
        s = ConnectionStatusFeature.State(status: .connecting)
        #expect(s.arcProgressState == .step(.initializingNym))

        for step in ArcProgressState.Step.allCases {
            let state = ConnectionStatusFeature.State(
                lastDisplayedStep: step,
                status: .connecting
            )
            #expect(state.arcProgressState == .step(step))
        }
    }
}

// MARK: - Helpers

@MainActor
private func makeStore(
    initialState: ConnectionStatusFeature.State,
    tunnelStatus: TunnelStatus = .unknown,
    tunnelConnectingState: TunnelConnectingState? = nil,
    lastError: (any Error)? = nil,
    clock: TestClock<Duration> = TestClock()
) async -> TestStore<ConnectionStatusFeature.State, ConnectionStatusFeature.Action> {
    withDependencies {
        $0.connectionManager.observe = { .never }
        $0.connectionManager.tunnelStatus = { tunnelStatus }
        $0.connectionManager.tunnelConnectingState = { tunnelConnectingState }
        $0.connectionManager.lastError = { lastError }
        $0.continuousClock = clock
    } operation: {
        TestStore(initialState: initialState) {
            ConnectionStatusFeature()
        }
    }
}
