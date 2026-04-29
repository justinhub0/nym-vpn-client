#if os(macOS)
import ConnectionTypes
import Dependencies
import Foundation
import GRPCManagerClient
import Logging
import TunnelStatus

// MARK: - ConnectionStateManager

@MainActor private final class ConnectionStateManager {
    static let shared = ConnectionStateManager()

    nonisolated init() {}

    private let logger = Logger(label: "ConnectionManager macOS")
    private var continuations: [UUID: AsyncStream<ConnectionManagerClient.Event>.Continuation] = [:]
    private var setupTask: Task<Void, Never>?

    @Dependency(\.grpcManager)
    private var grpcManager

    private(set) var tunnelStatus: TunnelStatus = .unknown {
        didSet { broadcast(.tunnelStatusChanged(tunnelStatus)) }
    }
    private(set) var connectedDate: Date? {
        didSet { broadcast(.connectedDateChanged(connectedDate)) }
    }
    private(set) var connectionRetryAttempt: Int? {
        didSet { broadcast(.connectionRetryAttemptChanged(connectionRetryAttempt)) }
    }
    private(set) var afterDisconnectAction: AfterDisconnectAction? {
        didSet { broadcast(.afterDisconnectActionChanged(afterDisconnectAction)) }
    }
    private(set) var lastError: (any Error)? {
        didSet { broadcast(.lastErrorChanged(lastError)) }
    }
    private(set) var tunnelConnectingState: TunnelConnectingState? {
        didSet { broadcast(.tunnelConnectingStateChanged(tunnelConnectingState)) }
    }
    private(set) var connectionInfoData: ConnectionInfoData? {
        didSet { broadcast(.connectionInfoDataChanged(connectionInfoData)) }
    }

    private var lastAppliedConfig: ConnectionConfig?

    // MARK: - Observation

    nonisolated func makeEventStream() -> AsyncStream<ConnectionManagerClient.Event> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<ConnectionManagerClient.Event>.makeStream()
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

    private func broadcast(_ event: ConnectionManagerClient.Event) {
        for continuation in continuations.values {
            continuation.yield(event)
        }
    }

    // MARK: - Lifecycle

    func setup() {
        guard setupTask == nil else { return }
        setupTask = Task { [weak self] in
            guard let self else { return }
            for await event in grpcManager.observe() {
                guard !Task.isCancelled else { break }
                handle(event: event)
            }
        }
    }

    @MainActor private func handle(event: GRPCManagerClient.Event) {
        switch event {
        case .tunnelStatusChanged(let status):
            tunnelStatus = status
        case .errorReasonChanged(let error):
            lastError = error
        case .connectedDateChanged(let date):
            connectedDate = date
        case .connectionRetryAttemptChanged(let attempt):
            connectionRetryAttempt = attempt
        case .tunnelConnectingStateChanged(let state):
            tunnelConnectingState = state
        case .connectionInfoDataChanged(let data):
            connectionInfoData = data
        default:
            break
        }
    }

    // MARK: - Connection

    func connectDisconnect() async throws {
        switch tunnelStatus {
        case .connected, .connecting, .offlineReconnect, .error:
            try await grpcManager.disconnect()
        case .disconnected, .disconnecting, .reasserting, .restarting, .offline, .unknown:
            try await grpcManager.connect()
        }
    }

    func disconnectAndWaitForDisconnected() async {
        guard tunnelStatus != .disconnected else { return }
        try? await grpcManager.disconnect()
        await waitForTunnelStatus(.disconnected)
    }

    func updateConnectionConfig(config: ConnectionConfig, forceReconnect: Bool) {
        guard forceReconnect || lastAppliedConfig != config else { return }
        lastAppliedConfig = config
        Task { [weak self] in
            try? await self?.grpcManager.updateConfig(newConfig: config)
        }
    }

    // MARK: - Helpers

    private func waitForTunnelStatus(_ target: TunnelStatus) async {
        for await event in makeEventStream() {
            if case .tunnelStatusChanged(let status) = event, status == target {
                return
            }
        }
    }
}

// MARK: - DependencyKey

extension ConnectionManagerClient: DependencyKey {
    public static var liveValue: ConnectionManagerClient {
        ConnectionManagerClient(
            observe: { ConnectionStateManager.shared.makeEventStream() },
            setup: { await ConnectionStateManager.shared.setup() },
            connectDisconnect: { try await ConnectionStateManager.shared.connectDisconnect() },
            disconnectBeforeLogout: { await ConnectionStateManager.shared.disconnectAndWaitForDisconnected() },
            disconnectAndWaitForDisconnected: {
                await ConnectionStateManager.shared.disconnectAndWaitForDisconnected()
            },
            resetVpnProfile: {},
            updateConnectionConfig: { config, forceReconnect in
                MainActor.assumeIsolated {
                    ConnectionStateManager.shared.updateConnectionConfig(config: config, forceReconnect: forceReconnect)
                }
            },
            tunnelStatus: { MainActor.assumeIsolated { ConnectionStateManager.shared.tunnelStatus } },
            isTunnelManagerLoaded: { .success(()) },
            connectedDate: { MainActor.assumeIsolated { ConnectionStateManager.shared.connectedDate } },
            connectionRetryAttempt: {
                MainActor.assumeIsolated { ConnectionStateManager.shared.connectionRetryAttempt }
            },
            afterDisconnectAction: { MainActor.assumeIsolated { ConnectionStateManager.shared.afterDisconnectAction } },
            lastError: { MainActor.assumeIsolated { ConnectionStateManager.shared.lastError } },
            tunnelConnectingState: { MainActor.assumeIsolated { ConnectionStateManager.shared.tunnelConnectingState } },
            connectionInfoData: { MainActor.assumeIsolated { ConnectionStateManager.shared.connectionInfoData } }
        )
    }
}
#endif
