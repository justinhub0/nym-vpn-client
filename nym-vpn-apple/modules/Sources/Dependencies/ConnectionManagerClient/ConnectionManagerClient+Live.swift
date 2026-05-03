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

    init() {}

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
    private(set) var connectionConfig: ConnectionConfig? {
        didSet {
            guard let connectionConfig, connectionConfig != oldValue else { return }
            broadcast(.connectionConfigChanged(connectionConfig))
        }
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
        Task { [weak self] in
            guard let self else { return }
            if let initial = await grpcManager.config() {
                await MainActor.run { self.connectionConfig = initial }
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
        case .configChanged(let config):
            connectionConfig = config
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
            guard let self else { return }
            do {
                try await grpcManager.updateConfig(newConfig: config)
                await MainActor.run { self.connectionConfig = config }
            } catch {
                await MainActor.run { self.lastError = error }
            }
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
                Task { @MainActor in
                    ConnectionStateManager.shared.updateConnectionConfig(config: config, forceReconnect: forceReconnect)
                }
            },
            tunnelStatus: { mainSync { ConnectionStateManager.shared.tunnelStatus } },
            isTunnelManagerLoaded: { .success(()) },
            connectedDate: { mainSync { ConnectionStateManager.shared.connectedDate } },
            connectionRetryAttempt: {
                mainSync { ConnectionStateManager.shared.connectionRetryAttempt }
            },
            afterDisconnectAction: { mainSync { ConnectionStateManager.shared.afterDisconnectAction } },
            lastError: { mainSync { ConnectionStateManager.shared.lastError } },
            tunnelConnectingState: { mainSync { ConnectionStateManager.shared.tunnelConnectingState } },
            connectionInfoData: { mainSync { ConnectionStateManager.shared.connectionInfoData } },
            connectionConfig: { mainSync { ConnectionStateManager.shared.connectionConfig } }
        )
    }
}

// MARK: - Main-thread synchronous read helper

/// Synchronously reads MainActor-isolated state from any thread.
///
/// `MainActor.assumeIsolated` traps when called off the main thread (it runs a
/// `dispatch_assert_queue` precondition). TCA `.run` effects execute on Swift
/// Concurrency cooperative-pool threads, so any liveValue accessor that bridges
/// from a `@Sendable` sync closure into MainActor state must be safe from any
/// thread. This helper takes the fast path when already on main, and otherwise
/// hops via `DispatchQueue.main.sync`. That hop is safe here because effects
/// never block the main thread while these accessors run.
@inline(__always)
private func mainSync<T>(_ work: @MainActor () -> T) -> T {
    if Thread.isMainThread {
        return MainActor.assumeIsolated(work)
    } else {
        return DispatchQueue.main.sync { MainActor.assumeIsolated(work) }
    }
}
#endif
