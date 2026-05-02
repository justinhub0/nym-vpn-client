#if os(macOS)
import ConnectionTypes
import Dependencies
import ErrorReason
import Foundation
import Logging
import MessageModels
import NymVPNRpc
import TunnelStatus

// MARK: - Constants

private let rpcReconnectDelay = Duration.seconds(5)

// MARK: - RPCTunnelObserver

private final class RPCTunnelObserver: TunnelEventObserver, @unchecked Sendable {
    let stream: AsyncStream<TunnelEvent>
    private let cont: AsyncStream<TunnelEvent>.Continuation

    init() {
        (stream, cont) = AsyncStream<TunnelEvent>.makeStream()
    }

    func onTunnelEvent(event: TunnelEvent) {
        cont.yield(event)
    }

    func onClose() {
        cont.finish()
    }
}

// MARK: - RpcClientManager

@MainActor private final class RpcClientManager {
    static let shared = RpcClientManager()

    init() {
        Task { @MainActor [self] in
            setup()
        }
    }

    private let logger = Logger(label: "GRPC Manager")
    private var rpcClient: RpcClient?
    private var listenToEventsObserver: StreamObserver?
    private var versionPingTask: Task<Void, Never>?

    private(set) var isServing = false {
        didSet { broadcast(.isServingChanged(isServing)) }
    }
    private(set) var tunnelStatus: TunnelStatus = .unknown {
        didSet { broadcast(.tunnelStatusChanged(tunnelStatus)) }
    }
    private(set) var errorReason: (any Error)? {
        didSet { broadcast(.errorReasonChanged(errorReason)) }
    }
    private(set) var connectedDate: Date? {
        didSet { broadcast(.connectedDateChanged(connectedDate)) }
    }
    private(set) var connectionRetryAttempt: Int? {
        didSet { broadcast(.connectionRetryAttemptChanged(connectionRetryAttempt)) }
    }
    private(set) var tunnelConnectingState: TunnelConnectingState? {
        didSet { broadcast(.tunnelConnectingStateChanged(tunnelConnectingState)) }
    }
    private(set) var connectionInfoData: ConnectionInfoData? {
        didSet { broadcast(.connectionInfoDataChanged(connectionInfoData)) }
    }
    private(set) var networkName: String? {
        didSet { broadcast(.networkNameChanged(networkName)) }
    }
    private(set) var daemonVersion = "unknown" {
        didSet { broadcast(.daemonVersionChanged(daemonVersion)) }
    }

    private var continuations: [UUID: AsyncStream<GRPCManagerClient.Event>.Continuation] = [:]

    // MARK: - Observation

    nonisolated func makeEventStream() -> AsyncStream<GRPCManagerClient.Event> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<GRPCManagerClient.Event>.makeStream()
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

    private func broadcast(_ event: GRPCManagerClient.Event) {
        for continuation in continuations.values {
            continuation.yield(event)
        }
    }

    // MARK: - Lifecycle

    func setup() {
        Task { @MainActor [weak self] in
            try? await self?.configureRpcClient()
            await self?.pingDaemonInitialStatus()
        }
    }

    private func configureRpcClient() async throws {
        do {
            let rpcClient = try await RpcClient()
            self.rpcClient = rpcClient

            let observer = RPCTunnelObserver()
            listenToEventsObserver = try await rpcClient.listenToEvents(observer: observer)

            Task { [weak self] in
                for await event in observer.stream {
                    self?.didReceive(event: event)
                }
                await self?.onDisconnect()
            }

            stopInitialStatusPinger()
            startDaemonInitialStatusPingerIfNeeded()
        } catch {
            let errorDescription = (error as? RpcError)?.displayChain() ?? error.localizedDescription
            logger.error("Failed to connect RpcClient: \(errorDescription)")
            try? await Task.sleep(for: rpcReconnectDelay)
            setup()
        }
    }

    private func didReceive(event: TunnelEvent) {
        switch event {
        case let .newState(tunnelState):
            updateTunnelStatus(with: tunnelState)
        case let .configChanged(vpnServiceConfig):
            broadcast(.configChanged(ConnectionConfig(from: vpnServiceConfig)))
        case .mixnetState, .accountState:
            break
        }
    }

    private func onDisconnect() async {
        logger.warning("🛩️ RPC connection closed")
        isServing = false
        tunnelStatus = .unknown
        listenToEventsObserver = nil
        stopInitialStatusPinger()
        rpcClient = nil
        try? await Task.sleep(for: rpcReconnectDelay)
        setup()
    }

    // MARK: - Tunnel Status

    private func updateTunnelStatus(with state: TunnelState) {
        switch state {
        case let .connected(details):
            connectedDate = Date(timeIntervalSince1970: Double(details.connectedAt))
            tunnelStatus = .connected
            connectionInfoData = ConnectionInfoData(
                entryGatewayId: details.entryGateway.id,
                exitGatewayId: details.exitGateway.id
            )
        case let .connecting(retryAttempt: retryAttempt, state: state, tunnelType: _, connectionData: connectionData):
            connectionRetryAttempt = Int(retryAttempt)
            tunnelStatus = .connecting
            tunnelConnectingState = TunnelConnectingState(with: state)
            connectionInfoData = ConnectionInfoData(
                entryGatewayId: connectionData?.entryGateway.id,
                exitGatewayId: connectionData?.exitGateway.id
            )
        case .disconnected:
            tunnelStatus = .disconnected
            connectionInfoData = nil
        case let .disconnecting(afterDisconnect):
            switch afterDisconnect {
            case .nothing, .error:
                tunnelStatus = .disconnecting
            case .reconnect:
                tunnelStatus = .connecting
            case .offline:
                tunnelStatus = .offline
            }
            connectionInfoData = nil
        case let .error(details):
            tunnelStatus = .error
            errorReason = resolveError(with: details)
        case let .offline(reconnect: reconnect):
            tunnelStatus = reconnect ? .offlineReconnect : .offline
        }

        guard !isServing else { return }
        isServing = true
    }

    private func resolveError(with tunnelStateError: ErrorStateReason) -> (any Error)? {
        switch tunnelStateError {
        case .setFirewallPolicy:
            ErrorReason.setFirewallPolicy
        case .setRouting:
            ErrorReason.setRouting
        case .sameEntryAndExitGateway:
            ErrorReason.sameEntryAndExitGateway
        case .invalidEntryGatewayCountry:
            ErrorReason.invalidEntryGatewayCountry
        case .invalidExitGatewayCountry:
            ErrorReason.invalidExitGatewayCountry
        case .maxDevicesReached:
            ErrorReason.maxDevicesReached
        case .bandwidthExceeded:
            ErrorReason.bandwidthExceeded
        case .setDns:
            ErrorReason.setDns
        case let .internal(code):
            ErrorReason.internalError(code)
        case .deviceTimeOutOfSync:
            ErrorReason.deviceTimeOutOfSync
        case .ipv6Unavailable:
            ErrorReason.ipv6Unavailable
        case .inactiveSubscription:
            ErrorReason.inactiveSubscription
        case .tunDevice:
            ErrorReason.tunDevice
        case .tunnelProvider:
            ErrorReason.tunnelProvider
        case .inactiveAccount:
            ErrorReason.inactiveAccount
        case .deviceLoggedOut:
            ErrorReason.deviceLoggedOut
        case .credentialWastedOnEntryGateway:
            ErrorReason.credentialWastedOnEntryGateway
        case .credentialWastedOnExitGateway:
            ErrorReason.credentialWastedOnExitGateway
        case .performantEntryGatewayUnavailable:
            ErrorReason.performantEntryGatewayUnavailable
        case .performantExitGatewayUnavailable:
            ErrorReason.performantExitGatewayUnavailable
        case .invalidEntryGatewayIdentity:
            ErrorReason.invalidEntryGatewayCountry
        case .invalidExitGatewayIdentity:
            ErrorReason.invalidExitGatewayIdentity
        case .needFullDiskPermissions:
            ErrorReason.needFullDiskPermissions
        case .splitTunnel:
            ErrorReason.splitTunnel
        }
    }

    // MARK: - Version Pinger

    private func startDaemonInitialStatusPingerIfNeeded() {
        guard versionPingTask == nil || versionPingTask?.isCancelled == true else { return }
        versionPingTask = Task { [weak self] in
            await self?.pingDaemonInitialStatus()
        }
    }

    private func stopInitialStatusPinger() {
        versionPingTask?.cancel()
        versionPingTask = nil
    }

    private func pingDaemonInitialStatus() async {
        var retryCount = 0
        while !isServing {
            do {
                try await version()
                guard let tunnelState = try await rpcClient?.getTunnelState() else { return }
                updateTunnelStatus(with: tunnelState)
            } catch is CancellationError {
                return
            } catch {
                logger.debug("pingDaemonInitialStatus error: \(error)")
            }

            if !isServing {
                retryCount += 1
                if retryCount == 2 {
                    daemonVersion = "update"
                }
                do {
                    try await Task.sleep(for: .seconds(5))
                } catch is CancellationError {
                    logger.debug("pingDaemonInitialStatus cancelled during sleep")
                    return
                } catch {
                    logger.debug("Ping Daemon initial status: \(error)")
                }
            }
            if isServing {
                stopInitialStatusPinger()
            }
        }
    }
}

// MARK: - Connection

private extension RpcClientManager {
    func config() async -> ConnectionConfig? {
        await Task.detached { [weak self] in
            guard let cfg = try? await self?.rpcClient?.getConfig() else { return nil }
            return ConnectionConfig(from: cfg)
        }.value
    }

    func updateConfig(newConfig: ConnectionConfig) async throws {
        guard let oldConfig = await config() else { return }

        if oldConfig.entry != newConfig.entry {
            try await rpcClient?.setEntryPoint(entryPoint: newConfig.entryPoint)
        }
        if oldConfig.exit != newConfig.exit {
            try await rpcClient?.setExitPoint(exitPoint: newConfig.exitPoint)
        }
        if oldConfig.disableIpv6 != newConfig.disableIpv6 {
            try await rpcClient?.setDisableIpv6(disableIpv6: newConfig.disableIpv6)
        }
        if oldConfig.enableTwoHop != newConfig.enableTwoHop {
            try await rpcClient?.setEnableTwoHop(enableTwoHop: newConfig.enableTwoHop)
        }
        if oldConfig.enableBridges != newConfig.enableBridges {
            try await rpcClient?.setEnableBridges(enableBridges: newConfig.enableBridges)
        }
        if oldConfig.allowLan != newConfig.allowLan {
            try await rpcClient?.setAllowLan(allowLan: newConfig.allowLan)
        }
        if oldConfig.enableLewes != newConfig.enableLewes {
            try await rpcClient?.setEnableLewesProtocol(enableLewesProtocol: newConfig.enableLewes)
        }
        if oldConfig.enableAdBlocking != newConfig.enableAdBlocking {
            try await rpcClient?.setEnableAdBlocking(enableAdBlocking: newConfig.enableAdBlocking)
        }
        if oldConfig.mixnetTuningConfig != newConfig.mixnetTuningConfig {
            try await rpcClient?.setMixnetTrafficConfig(
                mixnetTrafficConfig: newConfig.mixnetTuningConfig.mixnetTrafficConfig()
            )
        }
        if oldConfig.splitTunnelConfig != newConfig.splitTunnelConfig {
            try await updateSplitTunnelConfig(
                oldConfig: oldConfig.splitTunnelConfig,
                newConfig: newConfig.splitTunnelConfig
            )
        }
        if oldConfig.gatewaySelectionAlgorithmConfig.algorithm != newConfig.gatewaySelectionAlgorithmConfig.algorithm {
            try await rpcClient?.setGatewaySelectionAlgorithm(
                gatewaySelectionAlgorithm: newConfig.gatewaySelectionAlgorithmConfig.algorithm.sdkValue
            )
        }
        if oldConfig.gatewaySelectionAlgorithmConfig.enableGeoLocation != newConfig.gatewaySelectionAlgorithmConfig.enableGeoLocation {
            try await rpcClient?.setEnableGeoLocation(
                enableGeoLocation: newConfig.gatewaySelectionAlgorithmConfig.enableGeoLocation
            )
        }
    }

    func updateSplitTunnelConfig(oldConfig: SplitTunnelConfig, newConfig: SplitTunnelConfig) async throws {
        if oldConfig.isEnabled != newConfig.isEnabled {
            try await rpcClient?.setEnableSplitTunnel(enable: newConfig.isEnabled)
        }
        let diff = oldConfig.diff(comparedTo: newConfig)
        for path in diff.removed {
            try await rpcClient?.removeSplitTunnelApp(app: SplitApp(path: path))
        }
        for path in diff.added {
            try await rpcClient?.addSplitTunnelApp(app: SplitApp(path: path))
        }
    }

    func connect() async throws {
        try await Task.detached { [weak self] in
            try await self?.rpcClient?.connectTunnel()
        }.value
    }

    func disconnect() async throws {
        try await Task.detached { [weak self] in
            try await self?.rpcClient?.disconnectTunnel()
        }.value
    }

    func setEnableLewes(_ enabled: Bool) async throws {
        try await rpcClient?.setEnableLewesProtocol(enableLewesProtocol: enabled)
    }

    func setEnableAdBlocking(_ enabled: Bool) async throws {
        try await rpcClient?.setEnableAdBlocking(enableAdBlocking: enabled)
    }

    func setDisableIpv6(_ disabled: Bool) async throws {
        try await rpcClient?.setDisableIpv6(disableIpv6: disabled)
    }

    func setAllowLan(_ allowed: Bool) async throws {
        try await rpcClient?.setAllowLan(allowLan: allowed)
    }
}

// MARK: - Credentials

private extension RpcClientManager {
    func storeAccount(with request: StoreAccountRequest) async throws {
        guard let rpcClient else { throw GRPCConnectionError.notConnected }
        try await Task.detached { [rpcClient] in
            try await rpcClient.storeAccount(request: request)
        }.value
    }

    func forgetAccount() async throws {
        try await Task.detached { [weak self] in
            try await self?.rpcClient?.forgetAccount()
        }.value
    }

    func isAccountStored() async throws -> Bool {
        try await Task.detached { [weak self] in
            try await self?.rpcClient?.isAccountStored() ?? false
        }.value
    }

    func accountSummary() async throws -> AccountSummary? {
        try await Task.detached { [weak self] in
            guard let summary = try await self?.rpcClient?.getAccountSummary() else { return nil }
            let innerSub = summary.subscription?.subscription
            return AccountSummary(
                validUntilTimeInterval: innerSub?.validUntilUtc,
                trafficUsedGb: summary.trafficUsedGb,
                trafficLimitGb: summary.trafficLimitGb,
                trafficResetTimeInterval: summary.trafficResetTime,
                accountAddress: summary.accountAddr,
                cannonicalAccountAddress: summary.canonicalAccountAddr,
                accountAuthMethod: summary.authMethods.map { AccountAuthMethod(vpnAccountMethod: $0) },
                isLinked: summary.isLinked(),
                isActive: summary.isSubscriptionActive(),
                isAutoRenewEnabled: innerSub?.isRecurring ?? false,
                subscription: summary.subscription.map { Subscription(from: $0) }
            )
        }.value
    }

    func accountLinks(for locale: String) async throws -> (account: String?, signIn: String?, signUp: String?) {
        try await Task.detached { [weak self] in
            guard let links = try await self?.rpcClient?.getAccountLinks(locale: locale) else { return ("", "", "") }
            return (links.account, links.signIn, links.signUp)
        }.value
    }

    func privyLogin(locale: String, name: String, kind: NymDeeplinkKind) async throws -> String? {
        try await Task.detached { [weak self] in
            try await self?.rpcClient?.getDeeplink(
                params: GetDeeplinkParams(
                    client: .desktop,
                    locale: locale,
                    kind: kind.deeplinkKind,
                    name: name
                )
            )
        }.value
    }

    func storePrivyAccount(with callbackURLString: String) async throws {
        try await Task.detached { [weak self] in
            try await self?.rpcClient?.deeplinkStoreAccount(deeplinkCallbackUrl: callbackURLString)
        }.value
    }

    func handleSubscriptionPayment() async throws {
        try await Task.detached { [weak self] in
            try await self?.rpcClient?.handleSubscriptionPayment()
        }.value
    }

    func autologin(
        locale: String,
        name: String,
        deeplinkKind: NymDeeplinkKind
    ) async throws -> (url: String, pinCode: String)? {
        try await Task.detached { [weak self] in
            guard let result = try await self?.rpcClient?.getAutologinDeeplink(
                params: GetDeeplinkParams(
                    client: .desktop,
                    locale: locale,
                    kind: deeplinkKind.deeplinkKind,
                    name: name
                )
            ) else { return nil }
            return (url: result.url, pinCode: result.pinCode)
        }.value
    }
}

// MARK: - Devices

private extension RpcClientManager {
    func deviceIdentifier() async throws -> String? {
        try await Task.detached { [weak self] in
            try await self?.rpcClient?.getDeviceIdentity()
        }.value
    }

    func accountIdentifier() async throws -> String? {
        try await Task.detached { [weak self] in
            try await self?.rpcClient?.getAccountIdentity()
        }.value
    }
}

// MARK: - DNS

private extension RpcClientManager {
    func getDefaultDns() async throws -> [IpAddr] {
        try await rpcClient?.getDefaultDns() ?? []
    }

    func setEnableCustomDns(enable: Bool) async throws {
        try await rpcClient?.setEnableCustomDns(enable: enable)
    }

    func setCustomDns(dnsServers: [IpAddr]) async throws {
        try await rpcClient?.setCustomDns(dnsServers: dnsServers)
    }
}

// MARK: - Environment

private extension RpcClientManager {
    func switchEnvironment(to environment: String) async throws {
        logger.info("Changing env to \(environment)")
        try await Task.detached { [weak self] in
            try await self?.rpcClient?.setNetwork(network: environment)
        }.value
    }
}

// MARK: - Gateways

private extension RpcClientManager {
    func gateways(for type: NodeType) async throws -> [GatewayNode] {
        let gatewayType: GatewayType = switch type {
        case .entry:
            GatewayType.mixnetEntry
        case .exit:
            GatewayType.mixnetExit
        case .vpn:
            GatewayType.wg
        }
        return try await Task.detached { [weak self] in
            guard let result = try await self?.rpcClient?.listGateways(gwType: gatewayType)
            else { return [] }
            return result.compactMap { GatewayNode(with: $0) }
        }.value
    }
}

// MARK: - Info

private extension RpcClientManager {
    func version() async throws {
        do {
            guard let result = try await rpcClient?.getInfo() else {
                daemonVersion = "noVersion"
                return
            }
            daemonVersion = result.version
            networkName = result.nymNetwork.networkName
            logger.info("🛜 \(result.nymNetwork.networkName)")
        } catch {
            guard daemonVersion != "noVersion" && daemonVersion != "update" else { throw error }
            daemonVersion = "noVersion"
            throw error
        }
    }

    func updateErrorReporting(with isEnabled: Bool) async throws {
        if isEnabled {
            try await rpcClient?.enableSentry()
        } else {
            try await rpcClient?.disableSentry()
        }
    }

    func updateNetworkStatistics(with isEnabled: Bool) async throws {
        try await rpcClient?.networkStatsSetEnabled(enabled: isEnabled)
    }

    func needFullDiskAccess() async throws -> Bool {
        guard let rpcClient else { return false }
        return try await rpcClient.needFullDiskPermissions()
    }

    func runDiagnostic() async throws -> String? {
        try await rpcClient?.runDiagnostic()
    }
}

// MARK: - Logs

private extension RpcClientManager {
    func deleteLog() async throws {
        try await Task.detached { [weak self] in
            try await self?.rpcClient?.deleteLogFile()
        }.value
    }
}

// MARK: - Socks5

private extension RpcClientManager {
    func socks5Status() async throws -> Socks5Status? {
        try await rpcClient?.getSocks5Status()
    }

    func disableSocks5() async throws {
        try await rpcClient?.disableSocks5()
    }

    func enableSocks5(
        socks5Settings: Socks5Settings,
        httpRpcSettings: HttpRpcSettings,
        exitPoint: ExitPoint
    ) async throws {
        try await rpcClient?.enableSocks5(
            socks5Settings: socks5Settings,
            httpRpcSettings: httpRpcSettings,
            exitPoint: exitPoint
        )
    }
}

// MARK: - System Messages

private extension RpcClientManager {
    func fetchSystemMessages() async throws -> [NymNetworkMessage] {
        try await Task.detached { [weak self] in
            guard let result = try await self?.rpcClient?.getSystemMessages() else { return [] }
            return result.compactMap {
                NymNetworkMessage(name: $0.name, message: $0.message, properties: $0.properties)
            }
        }.value
    }

    func fetchCompatibleVersions() async throws -> (macOS: String?, core: String?) {
        try await Task.detached { [weak self] in
            guard let result = try await self?.rpcClient?.getNetworkCompatibility() else { return (nil, nil) }
            return (macOS: result.macos, core: result.core)
        }.value
    }

    func fetchFeatureFlags() async throws -> FeatureFlags? {
        try await Task.detached { [weak self] in
            try await self?.rpcClient?.getFeatureFlags()
        }.value
    }
}

// MARK: - TunnelConnectingState

private extension TunnelConnectingState {
    init(with state: EstablishConnectionState) {
        switch state {
        case .resolvingApiAddresses:
            self = .resolvingApiAddresses
        case .awaitingAccountReadiness:
            self = .awaitingAccountReadiness
        case .refreshingGateways:
            self = .refreshingGateways
        case .selectingGateways:
            self = .selectingGateways
        case .registeringWithGateways:
            self = .registeringWithGateways
        case .connectingTunnel:
            self = .connectingTunnel
        }
    }
}

// MARK: - DependencyKey

extension GRPCManagerClient: DependencyKey {
    public static var liveValue: GRPCManagerClient {
        GRPCManagerClient(
            observe: { RpcClientManager.shared.makeEventStream() },
            // Connection
            config: { await RpcClientManager.shared.config() },
            updateConfig: { try await RpcClientManager.shared.updateConfig(newConfig: $0) },
            connect: { try await RpcClientManager.shared.connect() },
            disconnect: { try await RpcClientManager.shared.disconnect() },
            setEnableLewes: { try await RpcClientManager.shared.setEnableLewes($0) },
            setEnableAdBlocking: { try await RpcClientManager.shared.setEnableAdBlocking($0) },
            setDisableIpv6: { try await RpcClientManager.shared.setDisableIpv6($0) },
            setAllowLan: { try await RpcClientManager.shared.setAllowLan($0) },
            // Credentials
            storeAccount: { try await RpcClientManager.shared.storeAccount(with: $0) },
            forgetAccount: { try await RpcClientManager.shared.forgetAccount() },
            isAccountStored: { try await RpcClientManager.shared.isAccountStored() },
            accountSummary: { try await RpcClientManager.shared.accountSummary() },
            accountLinks: { try await RpcClientManager.shared.accountLinks(for: $0) },
            privyLogin: { try await RpcClientManager.shared.privyLogin(locale: $0, name: $1, kind: $2) },
            storePrivyAccount: { try await RpcClientManager.shared.storePrivyAccount(with: $0) },
            handleSubscriptionPayment: { try await RpcClientManager.shared.handleSubscriptionPayment() },
            autologin: { try await RpcClientManager.shared.autologin(locale: $0, name: $1, deeplinkKind: $2) },
            // Devices
            deviceIdentifier: { try await RpcClientManager.shared.deviceIdentifier() },
            accountIdentifier: { try await RpcClientManager.shared.accountIdentifier() },
            // DNS
            getDefaultDns: { try await RpcClientManager.shared.getDefaultDns() },
            setEnableCustomDns: { try await RpcClientManager.shared.setEnableCustomDns(enable: $0) },
            setCustomDns: { try await RpcClientManager.shared.setCustomDns(dnsServers: $0) },
            // Environment
            switchEnvironment: { try await RpcClientManager.shared.switchEnvironment(to: $0) },
            // Gateways
            gateways: { try await RpcClientManager.shared.gateways(for: $0) },
            // Info
            version: { try await RpcClientManager.shared.version() },
            updateErrorReporting: { try await RpcClientManager.shared.updateErrorReporting(with: $0) },
            updateNetworkStatistics: { try await RpcClientManager.shared.updateNetworkStatistics(with: $0) },
            needFullDiskAccess: { try await RpcClientManager.shared.needFullDiskAccess() },
            runDiagnostic: { try await RpcClientManager.shared.runDiagnostic() },
            // Logs
            deleteLog: { try await RpcClientManager.shared.deleteLog() },
            // Socks5
            socks5Status: { try await RpcClientManager.shared.socks5Status() },
            disableSocks5: { try await RpcClientManager.shared.disableSocks5() },
            enableSocks5: {
                try await RpcClientManager.shared.enableSocks5(
                    socks5Settings: $0, httpRpcSettings: $1, exitPoint: $2
                )
            },
            // System Messages
            fetchSystemMessages: { try await RpcClientManager.shared.fetchSystemMessages() },
            fetchCompatibleVersions: { try await RpcClientManager.shared.fetchCompatibleVersions() },
            fetchFeatureFlags: { try await RpcClientManager.shared.fetchFeatureFlags() }
        )
    }
}
#endif
