#if os(macOS)
import ConnectionTypes
import Dependencies
import DependenciesMacros
import Foundation
import MessageModels
import NymVPNRpc
import TunnelStatus

@DependencyClient
public struct GRPCManagerClient: Sendable {
    // MARK: - State observation
    public var observe: @Sendable () -> AsyncStream<Event> = { .never }

    // MARK: - Connection
    public var config: @Sendable () async -> ConnectionConfig? = { nil }
    public var updateConfig: @Sendable (_ newConfig: ConnectionConfig) async throws -> Void
    public var connect: @Sendable () async throws -> Void
    public var disconnect: @Sendable () async throws -> Void
    public var setEnableLewes: @Sendable (_ enabled: Bool) async throws -> Void
    public var setEnableAdBlocking: @Sendable (_ enabled: Bool) async throws -> Void
    public var setDisableIpv6: @Sendable (_ disabled: Bool) async throws -> Void
    public var setAllowLan: @Sendable (_ allowed: Bool) async throws -> Void

    // MARK: - Credentials
    public var storeAccount: @Sendable (_ request: StoreAccountRequest) async throws -> Void
    public var forgetAccount: @Sendable () async throws -> Void
    public var isAccountStored: @Sendable () async throws -> Bool = { false }
    public var accountSummary: @Sendable () async throws -> AccountSummary?
    public var accountLinks: @Sendable (_ locale: String) async throws
        -> (account: String?, signIn: String?, signUp: String?) = { _ in (nil, nil, nil) }
    public var privyLogin: @Sendable (_ locale: String, _ name: String, _ kind: NymDeeplinkKind) async throws -> String?
    public var storePrivyAccount: @Sendable (_ callbackURLString: String) async throws -> Void
    public var handleSubscriptionPayment: @Sendable () async throws -> Void
    public var autologin: @Sendable (_ locale: String, _ name: String, _ deeplinkKind: NymDeeplinkKind) async throws
        -> (url: String, pinCode: String)?

    // MARK: - Devices
    public var deviceIdentifier: @Sendable () async throws -> String?
    public var accountIdentifier: @Sendable () async throws -> String?

    // MARK: - DNS
    public var getDefaultDns: @Sendable () async throws -> [IpAddr] = { [] }
    public var setEnableCustomDns: @Sendable (_ enable: Bool) async throws -> Void
    public var setCustomDns: @Sendable (_ dnsServers: [IpAddr]) async throws -> Void

    // MARK: - Environment
    public var switchEnvironment: @Sendable (_ environment: String) async throws -> Void

    // MARK: - Gateways
    public var gateways: @Sendable (_ type: NodeType) async throws -> [GatewayNode] = { _ in [] }

    // MARK: - Info
    public var version: @Sendable () async throws -> Void
    public var updateErrorReporting: @Sendable (_ isEnabled: Bool) async throws -> Void
    public var updateNetworkStatistics: @Sendable (_ isEnabled: Bool) async throws -> Void
    public var needFullDiskAccess: @Sendable () async throws -> Bool = { false }
    public var runDiagnostic: @Sendable () async throws -> String?

    // MARK: - Logs
    public var deleteLog: @Sendable () async throws -> Void

    // MARK: - Socks5
    public var socks5Status: @Sendable () async throws -> Socks5Status?
    public var disableSocks5: @Sendable () async throws -> Void
    public var enableSocks5: @Sendable (
        _ socks5Settings: Socks5Settings,
        _ httpRpcSettings: HttpRpcSettings,
        _ exitPoint: ExitPoint
    ) async throws -> Void

    // MARK: - System Messages
    public var fetchSystemMessages: @Sendable () async throws -> [NymNetworkMessage] = { [] }
    public var fetchCompatibleVersions: @Sendable () async throws -> (macOS: String?, core: String?) = { (nil, nil) }
    public var fetchFeatureFlags: @Sendable () async throws -> FeatureFlags?
}

// MARK: - GRPCConnectionError

public enum GRPCConnectionError: Error {
    case notConnected
}

// MARK: - Event

extension GRPCManagerClient {
    // @unchecked Sendable because `(any Error)?` is not Sendable
    public enum Event: @unchecked Sendable {
        case isServingChanged(Bool)
        case tunnelStatusChanged(TunnelStatus)
        case errorReasonChanged((any Error)?)
        case connectedDateChanged(Date?)
        case connectionRetryAttemptChanged(Int?)
        case tunnelConnectingStateChanged(TunnelConnectingState?)
        case connectionInfoDataChanged(ConnectionInfoData?)
        case configChanged(ConnectionConfig)
        case networkNameChanged(String?)
        case daemonVersionChanged(String)
    }
}

// MARK: - TestDependencyKey

extension GRPCManagerClient: TestDependencyKey {
    public static var testValue: GRPCManagerClient { GRPCManagerClient() }
}

// MARK: - DependencyValues

extension DependencyValues {
    public var grpcManager: GRPCManagerClient {
        get { self[GRPCManagerClient.self] }
        set { self[GRPCManagerClient.self] = newValue }
    }
}
#endif
