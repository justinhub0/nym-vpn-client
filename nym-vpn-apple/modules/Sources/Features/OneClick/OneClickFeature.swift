import ComposableArchitecture
import ConnectionManagerClient
import ConnectionTypes
import Foundation
import GatewayManagerClient
import Sharing
import TunnelStatus

@Reducer
public struct OneClickFeature {
    // MARK: - ConnectState

    public enum ConnectState: Equatable {
        case connected
        case connecting
        case disconnected
    }

    // MARK: - DisplayMode

    public enum DisplayMode: String, Codable, Equatable, Sendable, CaseIterable {
        case nerd
        case oneClick
        case powerUser
    }

    // MARK: - SpeedMode

    public enum SpeedMode: String, Codable, Equatable, Sendable, CaseIterable {
        case fast
        case anonymous
    }

    // MARK: - ServerScore

    public enum ServerScore: Equatable {
        case high
        case medium
        case low
        case offline
    }

    // MARK: - ServerLocation

    public struct ServerLocation: Equatable {
        public var countryCode: String
        public var region: String
        public var city: String

        public init(countryCode: String, region: String, city: String) {
            self.countryCode = countryCode
            self.region = region
            self.city = city
        }
    }

    // MARK: - ServerInfo

    public struct ServerInfo: Equatable {
        public var location: ServerLocation
        public var ipAddress: String
        public var score: ServerScore
        public var supportsPostQuantum: Bool

        public init(
            location: ServerLocation,
            ipAddress: String,
            score: ServerScore,
            supportsPostQuantum: Bool
        ) {
            self.location = location
            self.ipAddress = ipAddress
            self.score = score
            self.supportsPostQuantum = supportsPostQuantum
        }
    }

    // MARK: - SelectionPhase

    @CasePathable
    public enum SelectionPhase: Equatable {
        case selecting
        case selected(ServerInfo)
    }

    // MARK: - State

    @ObservableState
    public struct State: Equatable {
        public var connectState: ConnectState
        public var entrySelectionPhase: SelectionPhase
        public var selectionPhase: SelectionPhase

        @ObservationStateIgnored
        @Shared public var displayMode: DisplayMode
        @ObservationStateIgnored
        @Shared public var speedMode: SpeedMode

        /// Snapshot of the most recently observed `ConnectionConfig`, used as
        /// the base when deriving algorithm/two-hop changes for atomic
        /// `updateConnectionConfig` calls. `nil` until the first read on `.task`.
        public var connectionConfig: ConnectionConfig?

        /// Tracks whether we've completed the one-time first-launch migration
        /// of `SpeedMode` from the legacy `ConnectionConfig.enableTwoHop`.
        public var didReconcileSpeedFromConfig: Bool

        public init(
            connectState: ConnectState = .disconnected,
            entrySelectionPhase: SelectionPhase = .selecting,
            selectionPhase: SelectionPhase = .selecting,
            displayMode: Shared<DisplayMode> = Shared(wrappedValue: .oneClick, .oneClickDisplayMode),
            speedMode: Shared<SpeedMode> = Shared(wrappedValue: .fast, .oneClickSpeedMode),
            connectionConfig: ConnectionConfig? = nil,
            didReconcileSpeedFromConfig: Bool = false
        ) {
            self.connectState = connectState
            self.entrySelectionPhase = entrySelectionPhase
            self.selectionPhase = selectionPhase
            self._displayMode = displayMode
            self._speedMode = speedMode
            self.connectionConfig = connectionConfig
            self.didReconcileSpeedFromConfig = didReconcileSpeedFromConfig
        }

        /// Convenience initializer for previews and tests that supplies plain
        /// values for `displayMode`/`speedMode`. Backed by an in-memory
        /// `Shared` so persistence side-effects are avoided.
        public init(
            connectState: ConnectState = .disconnected,
            displayMode: DisplayMode,
            speedMode: SpeedMode = .fast,
            entrySelectionPhase: SelectionPhase = .selecting,
            selectionPhase: SelectionPhase = .selecting,
            connectionConfig: ConnectionConfig? = nil
        ) {
            self.init(
                connectState: connectState,
                entrySelectionPhase: entrySelectionPhase,
                selectionPhase: selectionPhase,
                displayMode: Shared(value: displayMode),
                speedMode: Shared(value: speedMode),
                connectionConfig: connectionConfig,
                didReconcileSpeedFromConfig: true
            )
        }
    }

    // MARK: - Action

    public enum Action: Equatable {
        case connectButtonTapped
        case connectDisconnectResponse(EquatableResult)
        case downCaretTapped
        case entryServerSelectionCompleted(ServerInfo)
        case observe(EquatableEvent)
        case serverSelectionCompleted(ServerInfo)
        case speedModeChanged(SpeedMode)
        case task
        case upCaretTapped
    }

    /// Wrapper to make `Result<Void, any Error>` Equatable for `TestStore`.
    public struct EquatableResult: Equatable, Sendable {
        public var error: NSError?
        public var isSuccess: Bool { error == nil }

        public init(_ result: Result<Void, any Error>) {
            switch result {
            case .success: self.error = nil
            case let .failure(err): self.error = err as NSError
            }
        }
    }

    /// Wrapper around the events this reducer cares about. We compare on the
    /// case payload only — events the reducer ignores aren't visible here.
    public enum EquatableEvent: Equatable, Sendable {
        case tunnelStatus(TunnelStatus)
        case connectionInfo(ConnectionInfoData?)
        case connectionConfig(ConnectionConfig)
        case other

        public init(_ event: ConnectionManagerClient.Event) {
            switch event {
            case let .tunnelStatusChanged(status): self = .tunnelStatus(status)
            case let .connectionInfoDataChanged(info): self = .connectionInfo(info)
            case let .connectionConfigChanged(cfg): self = .connectionConfig(cfg)
            default: self = .other
            }
        }
    }

    // MARK: - Dependencies

    @Dependency(\.connectionManager) var connectionManager
    @Dependency(\.gatewayManager) var gatewayManager

    public init() {}

    // MARK: - Body

    private enum CancelID { case observe }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .connectButtonTapped:
                switch state.connectState {
                case .connecting:
                    return .none
                case .disconnected, .connected:
                    return .run { send in
                        let result: Result<Void, any Error>
                        do {
                            try await connectionManager.connectDisconnect()
                            result = .success(())
                        } catch {
                            result = .failure(error)
                        }
                        await send(.connectDisconnectResponse(EquatableResult(result)))
                    }
                }

            case let .connectDisconnectResponse(response):
                _ = response
                // Status transitions arrive via `observe`. Failures surface
                // through `lastError` separately; we don't tweak `connectState`
                // here so the daemon remains the source of truth.
                return .none

            case .downCaretTapped:
                let newMode: DisplayMode
                switch state.displayMode {
                case .nerd: newMode = .powerUser
                case .powerUser: newMode = .oneClick
                case .oneClick: return .none
                }
                return applyDisplayMode(newMode, in: &state)

            case let .entryServerSelectionCompleted(info):
                state.entrySelectionPhase = .selected(info)
                return .none

            case let .observe(event):
                return reduce(event: event, into: &state)

            case let .serverSelectionCompleted(info):
                state.selectionPhase = .selected(info)
                return .none

            case let .speedModeChanged(mode):
                guard mode != state.speedMode else { return .none }
                state.$speedMode.withLock { $0 = mode }
                return pushConfig(in: &state)

            case .task:
                return .merge(
                    snapshotInitialState(in: &state),
                    .run { send in
                        for await event in connectionManager.observe() {
                            await send(.observe(EquatableEvent(event)))
                        }
                    }
                    .cancellable(id: CancelID.observe, cancelInFlight: true)
                )

            case .upCaretTapped:
                let newMode: DisplayMode
                switch state.displayMode {
                case .oneClick: newMode = .powerUser
                case .powerUser: newMode = .nerd
                case .nerd: return .none
                }
                return applyDisplayMode(newMode, in: &state)
            }
        }
    }

    // MARK: - Reducer helpers

    private func snapshotInitialState(in state: inout State) -> Effect<Action> {
        // Sync read of current status / info / config so the UI is correct
        // before any future events arrive via `observe()`.
        state.connectState = connectState(from: connectionManager.tunnelStatus())
        state.connectionConfig = connectionManager.connectionConfig()

        // First-launch migration: if the user's SpeedMode shared key is at the
        // default but their persisted ConnectionConfig says they were on 5-hop,
        // honor that prior choice rather than silently switching them to fast.
        if !state.didReconcileSpeedFromConfig,
           let cfg = state.connectionConfig {
            let suite = UserDefaults.standard
            let key = OneClickAppSettingKey.oneClickSpeedMode.rawValue
            if suite.object(forKey: key) == nil {
                let inferred: SpeedMode = cfg.enableTwoHop ? .fast : .anonymous
                state.$speedMode.withLock { $0 = inferred }
            }
            state.didReconcileSpeedFromConfig = true
        }

        if let info = connectionManager.connectionInfoData() {
            return .merge(
                resolveServerInfos(
                    for: info,
                    displayMode: state.displayMode,
                    speedMode: state.speedMode
                ),
                pushConfig(in: &state)
            )
        }
        return pushConfig(in: &state)
    }

    private func reduce(
        event: EquatableEvent,
        into state: inout State
    ) -> Effect<Action> {
        switch event {
        case let .tunnelStatus(status):
            state.connectState = connectState(from: status)
            return .none
        case let .connectionInfo(info):
            guard let info else {
                state.selectionPhase = .selecting
                state.entrySelectionPhase = .selecting
                return .none
            }
            return resolveServerInfos(
                for: info,
                displayMode: state.displayMode,
                speedMode: state.speedMode
            )
        case let .connectionConfig(cfg):
            state.connectionConfig = cfg
            return .none
        case .other:
            return .none
        }
    }

    /// Apply a `DisplayMode` change atomically: mutate the shared mode (forcing
    /// `.fast` when entering `.oneClick`), then push a single derived
    /// `ConnectionConfig` update so algorithm + geo + enableTwoHop reach the
    /// daemon together.
    private func applyDisplayMode(_ newMode: DisplayMode, in state: inout State) -> Effect<Action> {
        state.$displayMode.withLock { $0 = newMode }
        if newMode == .oneClick, state.speedMode != .fast {
            state.$speedMode.withLock { $0 = .fast }
        }
        return pushConfig(in: &state)
    }

    private func pushConfig(in state: inout State) -> Effect<Action> {
        guard let base = state.connectionConfig else { return .none }
        var next = base
        next.gatewaySelectionAlgorithmConfig = algorithmConfig(for: state.displayMode)
        next.enableTwoHop = state.speedMode == .fast
        guard next != base else { return .none }
        state.connectionConfig = next
        return .run { [next] _ in
            connectionManager.updateConnectionConfig(next, false)
        }
    }

    private func algorithmConfig(for mode: DisplayMode) -> GatewaySelectionAlgorithmConfig {
        switch mode {
        case .oneClick:
            return GatewaySelectionAlgorithmConfig(enableGeoLocation: true, algorithm: .auto)
        case .powerUser:
            return GatewaySelectionAlgorithmConfig(
                enableGeoLocation: true,
                algorithm: .autoEntryExplicitExit
            )
        case .nerd:
            return GatewaySelectionAlgorithmConfig(enableGeoLocation: false, algorithm: .explicit)
        }
    }

    private func connectState(from status: TunnelStatus) -> ConnectState {
        switch status {
        case .connected:
            return .connected
        case .connecting, .reasserting, .restarting, .offlineReconnect:
            return .connecting
        case .disconnected, .disconnecting, .error, .offline, .unknown:
            return .disconnected
        }
    }

    /// Resolve gateway IDs → `ServerInfo`. Mixnet 5-hop uses entry/exit node
    /// types; two-hop / WireGuard uses `.vpn`.
    private func resolveServerInfos(
        for info: ConnectionInfoData,
        displayMode: DisplayMode,
        speedMode: SpeedMode
    ) -> Effect<Action> {
        let isTwoHop = displayMode == .oneClick || speedMode == .fast
        let exitType: NodeType = isTwoHop ? .vpn : .exit
        let entryType: NodeType = isTwoHop ? .vpn : .entry
        return .run { send in
            if let exit = await gatewayManager.gatewayByIdAndType(info.exitGatewayId, exitType),
               let mapped = serverInfo(from: exit) {
                await send(.serverSelectionCompleted(mapped))
            }
            if let entry = await gatewayManager.gatewayByIdAndType(info.entryGatewayId, entryType),
               let mapped = serverInfo(from: entry) {
                await send(.entryServerSelectionCompleted(mapped))
            }
        }
    }
}

// MARK: - GatewayNode → ServerInfo

private func serverInfo(from gateway: GatewayNode) -> OneClickFeature.ServerInfo? {
    let countryCode = gateway.location?.twoLetterIsoCountryCode ?? ""
    let region = gateway.location?.region ?? countryCode
    let city = gateway.location?.city ?? gateway.name ?? gateway.id
    let ip = gateway.ipv4s.first ?? gateway.ipv6s.first ?? ""
    return OneClickFeature.ServerInfo(
        location: OneClickFeature.ServerLocation(
            countryCode: countryCode,
            region: region,
            city: city
        ),
        ipAddress: ip,
        score: score(from: gateway.mixnetScore),
        supportsPostQuantum: gateway.isQuicAvailable
    )
}

private func score(from node: GatewayNodeScore) -> OneClickFeature.ServerScore {
    switch node {
    case .high: return .high
    case .medium: return .medium
    case .low: return .low
    case .offline, .noScore: return .offline
    }
}

// MARK: - First-launch migration storage key

enum OneClickAppSettingKey: String {
    case oneClickDisplayMode
    case oneClickSpeedMode
}
