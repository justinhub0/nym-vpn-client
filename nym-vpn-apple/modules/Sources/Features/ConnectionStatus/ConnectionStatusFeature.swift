import Components
import ComposableArchitecture
import ConnectionManagerClient
import Foundation
import TunnelStatus

// MARK: - ConnectionStatusFeature

/// Feature that observes the live connection state and surfaces it as an
/// `ArcProgressState` for `ArcProgressView`.
///
/// Subscribes to `ConnectionManagerClient.observe()` and folds the relevant
/// events (`tunnelStatusChanged`, `tunnelConnectingStateChanged`,
/// `lastErrorChanged`) into a single derived `ArcProgressState`. Mirrors the
/// pattern used by `OneClickFeature` for AsyncStream consumption and uses an
/// `EquatableEvent` payload wrapper so `Action` does not need to conform to
/// `Equatable`.
@Reducer
public struct ConnectionStatusFeature {
    // MARK: - State

    @ObservableState
    public struct State: Equatable {
        public var hasFailure: Bool
        public var lastConnectingStep: TunnelConnectingState?
        public var lastDisplayedStep: ArcProgressState.Step?
        /// The localized error message from the most recent `lastErrorChanged` event.
        /// Stored so it is available when `tunnelStatus(.error)` arrives (events may
        /// arrive in any order).
        public var lastErrorMessage: String?
        public var mode: ArcProgressMode
        public var status: TunnelStatus

        public init(
            hasFailure: Bool = false,
            lastConnectingStep: TunnelConnectingState? = nil,
            lastDisplayedStep: ArcProgressState.Step? = nil,
            lastErrorMessage: String? = nil,
            mode: ArcProgressMode = .fast,
            status: TunnelStatus = .unknown
        ) {
            self.hasFailure = hasFailure
            self.lastConnectingStep = lastConnectingStep
            self.lastDisplayedStep = lastDisplayedStep
            self.lastErrorMessage = lastErrorMessage
            self.mode = mode
            self.status = status
        }

        /// Derived view state — the only thing `ArcProgressView` needs.
        ///
        /// While connecting, the displayed step lags the raw backend step so
        /// each ring sweep gets to play out in full (see queue logic in the
        /// reducer body). Terminal states bypass the queue entirely.
        public var arcProgressState: ArcProgressState {
            switch status {
            case .connected:
                return .connected
            case .error:
                return .failed
            case .connecting, .reasserting, .restarting, .offlineReconnect:
                return .step(lastDisplayedStep ?? .initializingNym)
            case .disconnecting:
                return .canceling
            case .disconnected, .offline, .unknown:
                return hasFailure ? .failed : .disconnected
            }
        }
    }

    // MARK: - Action

    public enum Action {
        case advanceDisplayedStep
        case delegate(DelegateAction)
        case observe(EquatableEvent)
        case setMode(ArcProgressMode)
        case task
    }

    /// Actions delegated upward to `AppFeature` for cross-cutting concerns
    /// (snackbar presentation, etc.) that live outside this reducer's scope.
    @CasePathable
    public enum DelegateAction: Sendable {
        /// A VPN tunnel failure was reported. `errorMessage` is the localized
        /// description from the backend; falls back to a generic message if nil.
        case connectionFailed(errorMessage: String?)
        /// A fresh connection attempt has started (used to clear stale failure
        /// snackbars before rings begin animating).
        case connectionStarted
    }

    /// Wrapper around the events this reducer cares about. Keeps `Action`
    /// off `Equatable` while still letting `TestStore` diff payloads.
    public enum EquatableEvent: Equatable, Sendable {
        case lastError(NSError?)
        case other
        case tunnelConnectingState(TunnelConnectingState?)
        case tunnelStatus(TunnelStatus)

        public init(_ event: ConnectionManagerClient.Event) {
            switch event {
            case let .tunnelStatusChanged(status):
                self = .tunnelStatus(status)
            case let .tunnelConnectingStateChanged(step):
                self = .tunnelConnectingState(step)
            case let .lastErrorChanged(error):
                self = .lastError(error.map { $0 as NSError })
            default:
                self = .other
            }
        }
    }

    // MARK: - Dependencies

    @Dependency(\.connectionManager) var connectionManager
    @Dependency(\.continuousClock) var clock

    public init() {}

    // MARK: - Body

    private enum CancelID { case observe, queue }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .advanceDisplayedStep:
                return advanceQueue(state: &state)

            case .delegate:
                return .none

            case let .observe(event):
                return reduce(event: event, into: &state)

            case let .setMode(mode):
                state.mode = mode
                return .none

            case .task:
                seedFromCurrentValues(into: &state)
                return .run { send in
                    for await event in connectionManager.observe() {
                        await send(.observe(EquatableEvent(event)))
                    }
                }
                .cancellable(id: CancelID.observe, cancelInFlight: true)
            }
        }
    }

    // MARK: - Reducer helpers

    private func reduce(event: EquatableEvent, into state: inout State) -> Effect<Action> {
        switch event {
        case let .tunnelStatus(status):
            return apply(status: status, into: &state)

        case let .tunnelConnectingState(step):
            state.lastConnectingStep = step
            return scheduleQueueIfNeeded(state: &state)

        case let .lastError(error):
            state.hasFailure = error != nil
            state.lastErrorMessage = error?.localizedDescription
            return .none

        case .other:
            return .none
        }
    }

    /// Updates `status` and either drains or restarts the displayed-step
    /// queue depending on whether we entered, stayed in, or left a connecting
    /// status.
    private func apply(status: TunnelStatus, into state: inout State) -> Effect<Action> {
        let wasConnecting = state.status.isConnectingLike

        if case .connecting = status {
            state.hasFailure = false
        }
        if case .connected = status {
            state.hasFailure = false
        }

        state.status = status

        switch status {
        case .connected:
            // Animation is replaced by the connected glow — drop the queue.
            state.lastDisplayedStep = .establishingConnection
            return .cancel(id: CancelID.queue)

        case .error:
            // Freeze the visual and notify parent to show the error snackbar.
            let message = state.lastErrorMessage
            return .merge(
                .cancel(id: CancelID.queue),
                .send(.delegate(.connectionFailed(errorMessage: message)))
            )

        case .disconnecting:
            return .cancel(id: CancelID.queue)

        case .disconnected, .offline, .unknown:
            // Reset so the next connect starts cleanly at the outer ring.
            state.lastDisplayedStep = nil
            state.lastConnectingStep = nil
            return .cancel(id: CancelID.queue)

        case .connecting, .reasserting, .restarting, .offlineReconnect:
            if !wasConnecting {
                // Fresh connect — start over at the outer ring; clear stale error.
                state.lastDisplayedStep = nil
                return .merge(
                    scheduleQueueIfNeeded(state: &state),
                    .send(.delegate(.connectionStarted))
                )
            }
            return scheduleQueueIfNeeded(state: &state)

        @unknown default:
            return .none
        }
    }

    /// Seeds state from the live `ConnectionManagerClient` getters at task
    /// start. If we're already mid-connect, snap the displayed step to the
    /// current backend step (joining mid-stream — no animation needed).
    private func seedFromCurrentValues(into state: inout State) {
        state.status = connectionManager.tunnelStatus()
        state.lastConnectingStep = connectionManager.tunnelConnectingState()
        let error = connectionManager.lastError()
        state.hasFailure = error != nil
        state.lastErrorMessage = error?.localizedDescription

        if state.status.isConnectingLike {
            state.lastDisplayedStep = arcStep(from: state.lastConnectingStep)
        } else if case .connected = state.status {
            state.lastDisplayedStep = .establishingConnection
        }
    }

    /// Schedules a single tick toward the latest target step, if needed.
    /// Uses `cancelInFlight: false` so an already-running tick keeps its
    /// pacing — the next tick will pick up the new target naturally.
    private func scheduleQueueIfNeeded(state: inout State) -> Effect<Action> {
        guard state.status.isConnectingLike else { return .none }
        let target = arcStep(from: state.lastConnectingStep)
        let displayed = state.lastDisplayedStep
        guard ordinal(of: displayed) < ordinal(of: target) else { return .none }
        let duration = state.mode.sweepDuration
        return .run { send in
            try await clock.sleep(for: duration)
            await send(.advanceDisplayedStep)
        }
        .cancellable(id: CancelID.queue, cancelInFlight: false)
    }

    /// Pops one step toward the current target and schedules the next tick
    /// if we still haven't caught up.
    private func advanceQueue(state: inout State) -> Effect<Action> {
        guard state.status.isConnectingLike else { return .none }
        let target = arcStep(from: state.lastConnectingStep)
        let nextOrdinal = ordinal(of: state.lastDisplayedStep) + 1
        let allCases = ArcProgressState.Step.allCases
        guard nextOrdinal < allCases.count, nextOrdinal <= ordinal(of: target) else {
            return .none
        }
        state.lastDisplayedStep = allCases[nextOrdinal]
        if ordinal(of: state.lastDisplayedStep) < ordinal(of: target) {
            let duration = state.mode.sweepDuration
            return .run { send in
                try await clock.sleep(for: duration)
                await send(.advanceDisplayedStep)
            }
            .cancellable(id: CancelID.queue, cancelInFlight: false)
        }
        return .none
    }
}

// MARK: - Step ordinal helpers

private func ordinal(of step: ArcProgressState.Step?) -> Int {
    guard let step,
          let index = ArcProgressState.Step.allCases.firstIndex(of: step)
    else {
        return -1
    }
    return index
}

private extension TunnelStatus {
    /// `true` for any status the arc treats as "in progress".
    var isConnectingLike: Bool {
        switch self {
        case .connecting, .reasserting, .restarting, .offlineReconnect:
            return true
        default:
            return false
        }
    }
}

// MARK: - Step mapping

/// Maps daemon-reported `TunnelConnectingState` to the visual step shown by
/// `ArcProgressView`. Falls back to `.initializingNym` when the daemon hasn't
/// reported a step yet (cold connect) or reports `.unrecognized`.
private func arcStep(from step: TunnelConnectingState?) -> ArcProgressState.Step {
    switch step {
    case .resolvingApiAddresses:    return .initializingNym
    case .awaitingAccountReadiness: return .authenticatingAccount
    case .refreshingGateways:       return .updatingServerList
    case .selectingGateways:        return .choosingBestServers
    case .registeringWithGateways:  return .registeringWithServers
    case .connectingTunnel:         return .establishingConnection
    case .unrecognized, .none:      return .initializingNym
    }
}
