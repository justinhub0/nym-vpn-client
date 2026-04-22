#if os(iOS)
import Combine
import Dependencies
import Foundation
import NetworkExtension
import ConnectionTypes
import TunnelStatus
import Tunnels

// MARK: - TunnelsStateBridge

@MainActor private final class TunnelsStateBridge {
    static let shared = TunnelsStateBridge()

    private var continuations: [UUID: AsyncStream<TunnelsManagerClient.Event>.Continuation] = [:]
    private var cancellables = Set<AnyCancellable>()
    private var tunnelObservationCancellables = Set<AnyCancellable>()

    private(set) var isTunnelManagerLoaded: Result<Void, Error>?
    private(set) var activeTunnel: Tunnel?
    private(set) var lastError: (any Error)?
    private(set) var currentTunnelStatus: TunnelStatus = .unknown
    private(set) var connectedDate: Date?
    private(set) var tunnelRetryAttempt: Int?
    private(set) var tunnelAfterDisconnectAction: AfterDisconnectAction?
    private(set) var tunnelConnectingState: TunnelConnectingState?
    private(set) var tunnelConnectionInfoData: ConnectionInfoData?

    private init() {
        setupObservation()
    }

    // MARK: - Observation

    nonisolated func makeEventStream() -> AsyncStream<TunnelsManagerClient.Event> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<TunnelsManagerClient.Event>.makeStream()
        Task { @MainActor [weak self] in
            self?.continuations[id] = continuation
        }
        continuation.onTermination = { _ in
            Task { @MainActor [weak self] in
                self?.continuations.removeValue(forKey: id)
            }
        }
        return stream
    }

    private func broadcast(_ event: TunnelsManagerClient.Event) {
        for continuation in continuations.values {
            continuation.yield(event)
        }
    }

    // MARK: - Setup

    private func setupObservation() {
        let manager = TunnelsManager.shared

        manager.$isLoaded
            .receive(on: DispatchQueue.main)
            .sink { [weak self] loaded in
                guard let self else { return }
                isTunnelManagerLoaded = loaded
                broadcast(.isTunnelManagerLoadedChanged(loaded))
            }
            .store(in: &cancellables)

        manager.$activeTunnel
            .receive(on: DispatchQueue.main)
            .sink { [weak self] tunnel in
                guard let self else { return }
                activeTunnel = tunnel
                broadcast(.activeTunnelChanged(tunnel.map { TunnelID($0.name) }))
                setupTunnelObservation(tunnel: tunnel)
            }
            .store(in: &cancellables)

        manager.$lastError
            .receive(on: DispatchQueue.main)
            .sink { [weak self] error in
                guard let self else { return }
                lastError = error
                broadcast(.lastErrorChanged(error))
            }
            .store(in: &cancellables)
    }

    private func setupTunnelObservation(tunnel: Tunnel?) {
        tunnelObservationCancellables.removeAll()
        guard let tunnel else {
            currentTunnelStatus = .unknown
            connectedDate = nil
            tunnelRetryAttempt = nil
            tunnelAfterDisconnectAction = nil
            tunnelConnectingState = nil
            tunnelConnectionInfoData = nil
            return
        }
        let tunnelID = TunnelID(tunnel.name)

        tunnel.$status
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard let self else { return }
                currentTunnelStatus = status
                broadcast(.tunnelStatusChanged(tunnelID, status))
                if status == .connected {
                    connectedDate = tunnel.tunnel.connection.connectedDate
                } else {
                    connectedDate = nil
                }
            }
            .store(in: &tunnelObservationCancellables)

        tunnel.$retryAttempt
            .receive(on: DispatchQueue.main)
            .sink { [weak self] attempt in
                guard let self else { return }
                tunnelRetryAttempt = attempt
                broadcast(.tunnelRetryAttemptChanged(attempt))
            }
            .store(in: &tunnelObservationCancellables)

        tunnel.$afterDisconnectAction
            .receive(on: DispatchQueue.main)
            .sink { [weak self] action in
                guard let self else { return }
                tunnelAfterDisconnectAction = action
                broadcast(.tunnelAfterDisconnectActionChanged(action))
            }
            .store(in: &tunnelObservationCancellables)

        tunnel.$lastError
            .receive(on: DispatchQueue.main)
            .sink { [weak self] error in
                guard let self else { return }
                broadcast(.tunnelLastErrorChanged(error))
            }
            .store(in: &tunnelObservationCancellables)

        tunnel.$tunnelConnectingState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                guard let self else { return }
                tunnelConnectingState = state
                broadcast(.tunnelConnectingStateChanged(state))
            }
            .store(in: &tunnelObservationCancellables)

        tunnel.$connectionInfoData
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] data in
                guard let self else { return }
                tunnelConnectionInfoData = data
                broadcast(.tunnelConnectionInfoDataChanged(data))
            }
            .store(in: &tunnelObservationCancellables)
    }

    // MARK: - Operations

    func loadTunnels() async throws {
        try await TunnelsManager.shared.loadTunnels()
    }

    func addUpdate(config: MixnetConfig, isOndemandEnabled: Bool) async throws -> TunnelID {
        let tunnel = try await TunnelsManager.shared.addUpdate(
            tunnelConfiguration: config,
            isOndemandEnabled: isOndemandEnabled
        )
        return TunnelID(tunnel.name)
    }

    func connect(tunnelID: TunnelID) async throws {
        guard let tunnel = TunnelsManager.shared.tunnels.first(where: { $0.name == tunnelID.name }) else { return }
        try await TunnelsManager.shared.connect(tunnel: tunnel)
    }

    func disconnect(tunnelID: TunnelID) {
        guard let tunnel = TunnelsManager.shared.tunnels.first(where: { $0.name == tunnelID.name }) else { return }
        TunnelsManager.shared.disconnect(tunnel: tunnel)
    }

    func resetVpnProfile() {
        TunnelsManager.shared.resetVpnProfile()
    }

    func disableOnDemandAndSave(tunnelID: TunnelID) async throws {
        guard let tunnel = TunnelsManager.shared.tunnels.first(where: { $0.name == tunnelID.name }) else { return }
        tunnel.tunnel.isOnDemandEnabled = false
        try await tunnel.saveToPreferencesAndLoadTunnels()
    }

    // MARK: - State accessors

    func tunnelStatus(for tunnelID: TunnelID) -> TunnelStatus {
        guard let tunnel = TunnelsManager.shared.tunnels.first(where: { $0.name == tunnelID.name }) else {
            return .unknown
        }
        return tunnel.status
    }

    func connectedDate(for tunnelID: TunnelID) -> Date? {
        guard let tunnel = TunnelsManager.shared.tunnels.first(where: { $0.name == tunnelID.name }),
              tunnel.status == .connected
        else {
            return nil
        }
        return tunnel.tunnel.connection.connectedDate
    }

    func currentMixnetConfig(for tunnelID: TunnelID) -> MixnetConfig? {
        guard let tunnel = TunnelsManager.shared.tunnels.first(where: { $0.name == tunnelID.name }),
              let proto = tunnel.tunnel.protocolConfiguration as? NETunnelProviderProtocol
        else {
            return nil
        }
        return proto.asMixnetConfig()
    }
}

// MARK: - DependencyKey

extension TunnelsManagerClient: DependencyKey {
    public static var liveValue: TunnelsManagerClient {
        TunnelsManagerClient(
            observe: { TunnelsStateBridge.shared.makeEventStream() },
            loadTunnels: { try await TunnelsStateBridge.shared.loadTunnels() },
            addUpdate: { try await TunnelsStateBridge.shared.addUpdate(config: $0, isOndemandEnabled: $1) },
            connect: { try await TunnelsStateBridge.shared.connect(tunnelID: $0) },
            disconnect: { id in MainActor.assumeIsolated { TunnelsStateBridge.shared.disconnect(tunnelID: id) } },
            resetVpnProfile: { MainActor.assumeIsolated { TunnelsStateBridge.shared.resetVpnProfile() } },
            disableOnDemandAndSave: { try await TunnelsStateBridge.shared.disableOnDemandAndSave(tunnelID: $0) },
            isTunnelManagerLoaded: { MainActor.assumeIsolated { TunnelsStateBridge.shared.isTunnelManagerLoaded } },
            activeTunnelID: { MainActor.assumeIsolated { TunnelsStateBridge.shared.activeTunnel.map { TunnelID($0.name) } } },
            lastError: { MainActor.assumeIsolated { TunnelsStateBridge.shared.lastError } },
            tunnelStatus: { id in MainActor.assumeIsolated { TunnelsStateBridge.shared.tunnelStatus(for: id) } },
            connectedDate: { id in MainActor.assumeIsolated { TunnelsStateBridge.shared.connectedDate(for: id) } },
            tunnelRetryAttempt: { MainActor.assumeIsolated { TunnelsStateBridge.shared.tunnelRetryAttempt } },
            tunnelAfterDisconnectAction: { MainActor.assumeIsolated { TunnelsStateBridge.shared.tunnelAfterDisconnectAction } },
            tunnelConnectingState: { MainActor.assumeIsolated { TunnelsStateBridge.shared.tunnelConnectingState } },
            tunnelConnectionInfoData: { MainActor.assumeIsolated { TunnelsStateBridge.shared.tunnelConnectionInfoData } },
            currentMixnetConfig: { id in MainActor.assumeIsolated { TunnelsStateBridge.shared.currentMixnetConfig(for: id) } }
        )
    }
}
#endif
