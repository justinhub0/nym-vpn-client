import Combine
import Foundation
import AppSettings
import ConnectionManagerClient
import ConnectionTypes
import Dependencies
import TunnelStatus
#if os(iOS)
import Tunnels
#endif
#if os(macOS)
import NotificationMessages
#endif

@MainActor public final class ConnectionManager: ObservableObject {
    @Dependency(\.connectionManager) private var client

    public static let shared = ConnectionManager()

    @Published public var currentTunnelStatus: TunnelStatus = .disconnected
    @Published public var isTunnelManagerLoaded: Result<Void, Error>?
    @Published public var connectedDate: Date?
    @Published public var connectionRetryAttempt: Int?
    @Published public var afterDisconnectAction: AfterDisconnectAction?
    @Published public var lastError: Error?
    @Published public var tunnelConnectingState: TunnelConnectingState?
    @Published public var connectionInfoData: ConnectionInfoData?

    @Published public var connectionType: ConnectionType
    public var entryGatewayType: NodeType { connectionType == .wireguard ? .vpn : .entry }
    public var exitGatewayType: NodeType { connectionType == .wireguard ? .vpn : .exit }

    @Published public var entryGateway: EntryGateway
    @Published public var exitRouter: ExitRouter
    @Published public var connectionConfig: ConnectionConfig

#if os(iOS)
    @Published public var activeTunnel: Tunnel?
#endif

    // TODO: remove once iOS tunnel supports reconnection
    public var isReconnecting = false
    public var isDisconnecting = false

    private var eventsTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    private let connectionStorage = ConnectionStorage.shared

    private init() {
        self.connectionType = connectionStorage.connectionType
        self.entryGateway = connectionStorage.entryGateway
        self.exitRouter = connectionStorage.exitRouter
        self.connectionConfig = connectionStorage.connectionConfig
        setupAppSettingsObservers()
        setupConnectionChangeObserver()
#if os(iOS)
        setupActiveTunnelObserver()
#endif
        eventsTask = Task { [weak self] in
            guard let self else { return }
            for await event in client.observe() {
                guard !Task.isCancelled else { break }
                handle(event: event)
            }
        }
        Task { await client.setup() }
    }

    // MARK: - Public API

    public func connectDisconnect() async throws {
        try await client.connectDisconnect()
    }

    public func disconnectBeforeLogout() async {
        await client.disconnectBeforeLogout()
    }

    public func resetVpnProfile() {
        client.resetVpnProfile()
    }
}

// MARK: - Event Handling

private extension ConnectionManager {
    func handle(event: ConnectionManagerClient.Event) {
        switch event {
        case .tunnelStatusChanged(let status):
            currentTunnelStatus = status
#if os(macOS)
            scheduleNotificationIfNeeded()
            updateTimeConnected()
#endif
        case .isTunnelManagerLoadedChanged(let loaded):
            isTunnelManagerLoaded = loaded
        case .connectedDateChanged(let date):
#if os(iOS)
            connectedDate = date
#endif
        case .connectionRetryAttemptChanged(let attempt):
            connectionRetryAttempt = attempt
        case .afterDisconnectActionChanged(let action):
            afterDisconnectAction = action
        case .lastErrorChanged(let error):
            lastError = error
        case .tunnelConnectingStateChanged(let state):
            tunnelConnectingState = state
        case .connectionInfoDataChanged(let data):
            connectionInfoData = data
        case .connectionTypeChanged(let type):
            connectionType = type
            connectionStorage.connectionConfig.enableTwoHop = type == .wireguard
        case .entryGatewayChanged(let gateway):
            entryGateway = gateway
        case .exitRouterChanged(let router):
            exitRouter = router
        case .connectionConfigChanged(let config):
            connectionConfig = config
        case .isReconnectingChanged(let value):
            isReconnecting = value
        case .isDisconnectingChanged(let value):
            isDisconnecting = value
        }
    }
}

// MARK: - Setup

private extension ConnectionManager {
    func setupAppSettingsObservers() {
        let appSettings = AppSettings.shared

        appSettings.$isQuicEnabledPublisher
            .removeDuplicates()
            .sink { [weak self] value in
                guard let self else { return }
                connectionConfig.enableBridges = value
                connectionStorage.connectionConfig.enableBridges = value
#if os(macOS)
                client.updateConnectionConfig(connectionConfig, false)
#endif
            }
            .store(in: &cancellables)

        appSettings.$shouldReconnectPublisher
            .removeDuplicates()
            .filter { $0 }
            .sink { [weak self] shouldReconnect in
                guard let self, shouldReconnect else { return }
                client.updateConnectionConfig(connectionConfig, true)
                AppSettings.shared.shouldReconnect = false
            }
            .store(in: &cancellables)

        appSettings.$isIPv6TrafficEnabledPublisher
            .removeDuplicates()
            .sink { [weak self] newValue in
                guard let self else { return }
                connectionConfig.disableIpv6 = !newValue
                connectionStorage.connectionConfig.disableIpv6 = !newValue
            }
            .store(in: &cancellables)

        appSettings.$isLanBypassEnabledPublisher
            .removeDuplicates()
            .sink { [weak self] newValue in
                guard let self else { return }
                connectionConfig.allowLan = newValue
                connectionStorage.connectionConfig.allowLan = newValue
            }
            .store(in: &cancellables)

        appSettings.$isAdBlockerEnabledPublisher
            .removeDuplicates()
            .sink { [weak self] newValue in
                guard let self else { return }
                connectionConfig.enableAdBlocking = newValue
                connectionStorage.connectionConfig.enableAdBlocking = newValue
            }
            .store(in: &cancellables)

#if os(macOS)
        appSettings.$isLewesEnabledPublisher
            .removeDuplicates()
            .sink { [weak self] newValue in
                guard let self else { return }
                connectionConfig.enableLewes = newValue
                connectionStorage.connectionConfig.enableLewes = newValue
                client.updateConnectionConfig(connectionConfig, false)
            }
            .store(in: &cancellables)
#endif
    }

    func setupConnectionChangeObserver() {
        $connectionConfig
            .sink { [weak self] newConfig in
                self?.connectionStorage.connectionConfig = newConfig
            }
            .store(in: &cancellables)
    }

#if os(iOS)
    func setupActiveTunnelObserver() {
        TunnelsManager.shared.$activeTunnel
            .receive(on: DispatchQueue.main)
            .sink { [weak self] tunnel in
                self?.activeTunnel = tunnel
            }
            .store(in: &cancellables)
    }
#endif
}

// MARK: - macOS specific

#if os(macOS)
private extension ConnectionManager {
    func updateTimeConnected() {
        guard currentTunnelStatus == .connected else {
            connectedDate = nil
            return
        }
        connectedDate = client.connectedDate()
    }

    func scheduleNotificationIfNeeded() {
        guard currentTunnelStatus == .disconnecting else { return }
        Task { await NotificationMessages.scheduleDisconnectNotification() }
    }
}
#endif

