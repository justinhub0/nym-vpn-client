#if os(iOS)
import AppSettings
import Combine
import ConnectionManagerClient
import ConnectionTypes
import Dependencies
import Foundation
import NetworkExtension
import PathManager
import TunnelMixnet
import TunnelStatus
import Tunnels

// MARK: - ConnectionStateManager (iOS)

@MainActor private final class ConnectionStateManager {
    static let shared = ConnectionStateManager()

    private var continuations: [UUID: AsyncStream<ConnectionManagerClient.Event>.Continuation] = [:]
    private var cancellables = Set<AnyCancellable>()
    private var setupDone = false
    private var setupTask: Task<Void, Never>?

    @Dependency(\.tunnelsManager) private var tunnelsManager

    private(set) var tunnelStatus: TunnelStatus = .unknown {
        didSet { broadcast(.tunnelStatusChanged(tunnelStatus)) }
    }
    private(set) var isTunnelManagerLoaded: Result<Void, Error>? {
        didSet { broadcast(.isTunnelManagerLoadedChanged(isTunnelManagerLoaded)) }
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

    private var activeTunnelID: TunnelID?
    var isReconnecting = false {
        didSet { broadcast(.isReconnectingChanged(isReconnecting)) }
    }
    var isDisconnecting = false {
        didSet { broadcast(.isDisconnectingChanged(isDisconnecting)) }
    }

    private init() {}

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
        guard !setupDone else { return }
        setupDone = true

        setupTask = Task { [weak self] in
            guard let self else { return }
            for await event in tunnelsManager.observe() {
                guard !Task.isCancelled else { break }
                handle(tunnelEvent: event)
            }
        }
    }

    private func handle(tunnelEvent: TunnelsManagerClient.Event) {
        switch tunnelEvent {
        case .isTunnelManagerLoadedChanged(let loaded):
            isTunnelManagerLoaded = loaded
        case .activeTunnelChanged(let tunnelID):
            activeTunnelID = tunnelID
        case .tunnelStatusChanged(_, let status):
            if status == .disconnecting, let action = afterDisconnectAction {
                switch action {
                case .offline:
                    tunnelStatus = .offline
                case .reconnect:
                    tunnelStatus = .connecting
                }
            }
            tunnelStatus = status
            if status == .connected, let tid = activeTunnelID {
                connectedDate = tunnelsManager.connectedDate(tid)
            } else {
                connectedDate = nil
            }
        case .tunnelRetryAttemptChanged(let attempt):
            connectionRetryAttempt = attempt
        case .tunnelAfterDisconnectActionChanged(let action):
            afterDisconnectAction = action
        case .tunnelLastErrorChanged(let error):
            lastError = error
        case .tunnelConnectingStateChanged(let state):
            tunnelConnectingState = state
        case .tunnelConnectionInfoDataChanged(let data):
            connectionInfoData = data
        case .lastErrorChanged(let error):
            lastError = error
        }
    }

    // MARK: - Connection

    func connectDisconnect() async throws {
        if shouldDisconnect() {
            isDisconnecting = true
            try await disconnectActiveTunnel()
            lastError = nil
        } else {
            let config = try generateConfig()
            try await connect(with: config)
        }
    }

    func disconnectAndWaitForDisconnected() async {
        guard tunnelStatus != .disconnected else { return }
        try? await disconnectActiveTunnel()
        await waitForTunnelStatus(.disconnected)
    }

    func resetVpnProfile() {
        tunnelsManager.resetVpnProfile()
    }

    func updateConnectionConfig(config: ConnectionConfig, forceReconnect: Bool) {
        ConnectionStorage.shared.connectionConfig = config
        broadcast(.connectionConfigChanged(config))
        Task { [weak self] in
            guard let self else { return }
            do {
                let newConfig = try generateConfig()
                guard tunnelStatus == .connected || tunnelStatus == .connecting,
                      let tid = activeTunnelID,
                      let existingConfig = tunnelsManager.currentMixnetConfig(tid),
                      forceReconnect || newConfig.toJson() != existingConfig.toJson(),
                      !isReconnecting
                else { return }
                isReconnecting = true
                defer { isReconnecting = false }
                try await disconnectActiveTunnel()
                await waitForTunnelStatus(.disconnected)
                try await connectDisconnect()
            } catch {
                lastError = error
            }
        }
    }

    // MARK: - Helpers

    private func connect(with config: MixnetConfig) async throws {
        try await tunnelsManager.loadTunnels()
        let tunnelID = try await tunnelsManager.addUpdate(config, true)
        activeTunnelID = tunnelID
        try await tunnelsManager.connect(tunnelID)
        AppSettings.shared.statisticsConnectionCount += 1
    }

    private func disconnectActiveTunnel() async throws {
        guard let tid = activeTunnelID, shouldDisconnect() else { return }
        if !isReconnecting {
            try await tunnelsManager.disableOnDemandAndSave(tid)
        }
        tunnelsManager.disconnect(tid)
    }

    private func shouldDisconnect() -> Bool {
        switch tunnelStatus {
        case .connected, .connecting, .reasserting, .restarting, .offlineReconnect, .error:
            return true
        case .disconnecting, .disconnected, .offline, .unknown:
            return false
        }
    }

    private func waitForTunnelStatus(_ target: TunnelStatus) async {
        for await event in makeEventStream() {
            if case .tunnelStatusChanged(let status) = event, status == target {
                return
            }
        }
    }

    private func generateConfig() throws -> MixnetConfig {
        let appSettings = AppSettings.shared
        let isErrorReportingEnabled = appSettings.currentEnv == "sandbox" ? true : appSettings.isErrorReportingOn
        let dataURL = try PathManager.dataFolderURL()
        let configURL = try PathManager.configFolderURL()

        let connectionStorage = ConnectionStorage.shared
        let connectionType = connectionStorage.connectionType
        let entryGateway = connectionStorage.entryGateway
        let exitRouter = connectionStorage.exitRouter
        let connectionConfig = connectionStorage.connectionConfig

        return MixnetConfig(
            entryGateway: entryGateway,
            exitRouter: exitRouter,
            configPath: configURL.path(),
            dataPath: dataURL.path(),
            customDns: appSettings.isCustomDnsEnabled ? appSettings.customDns : [],
            mixnetTuning: connectionConfig.mixnetTuningConfig,
            isErrorReportingEnabled: isErrorReportingEnabled,
            isStatisticsEnabled: appSettings.isStatisticsEnabled,
            isQuicEnabled: appSettings.isQuicEnabled,
            isLanBypassEnabled: appSettings.isLanBypassEnabled,
            isLewesEnabled: appSettings.isLewesEnabled,
            isAdBlockingEnabled: appSettings.isAdBlockerEnabled,
            isTwoHopEnabled: connectionType == .wireguard,
            gatewaySelectionAlgorithmConfig: connectionConfig.gatewaySelectionAlgorithmConfig
        )
    }
}

// MARK: - Retroactive DependencyKey

extension ConnectionManagerClient: @retroactive DependencyKey {
    public static var liveValue: ConnectionManagerClient {
        ConnectionManagerClient(
            observe: { ConnectionStateManager.shared.makeEventStream() },
            setup: { await ConnectionStateManager.shared.setup() },
            connectDisconnect: { try await ConnectionStateManager.shared.connectDisconnect() },
            disconnectBeforeLogout: {
                await ConnectionStateManager.shared.disconnectAndWaitForDisconnected()
                await MainActor.run { ConnectionStateManager.shared.resetVpnProfile() }
            },
            disconnectAndWaitForDisconnected: { await ConnectionStateManager.shared.disconnectAndWaitForDisconnected() },
            resetVpnProfile: {
                Task { @MainActor in ConnectionStateManager.shared.resetVpnProfile() }
            },
            updateConnectionConfig: { config, forceReconnect in
                Task { @MainActor in
                    ConnectionStateManager.shared.updateConnectionConfig(config: config, forceReconnect: forceReconnect)
                }
            },
            tunnelStatus: { mainSync { ConnectionStateManager.shared.tunnelStatus } },
            isTunnelManagerLoaded: { mainSync { ConnectionStateManager.shared.isTunnelManagerLoaded } },
            connectedDate: { mainSync { ConnectionStateManager.shared.connectedDate } },
            connectionRetryAttempt: { mainSync { ConnectionStateManager.shared.connectionRetryAttempt } },
            afterDisconnectAction: { mainSync { ConnectionStateManager.shared.afterDisconnectAction } },
            lastError: { mainSync { ConnectionStateManager.shared.lastError } },
            tunnelConnectingState: { mainSync { ConnectionStateManager.shared.tunnelConnectingState } },
            connectionInfoData: { mainSync { ConnectionStateManager.shared.connectionInfoData } },
            connectionConfig: { mainSync { ConnectionStorage.shared.connectionConfig } }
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
