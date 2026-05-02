import ConnectionTypes
import Dependencies
import DependenciesMacros
import Foundation
import Logging
import TunnelStatus

@DependencyClient
public struct ConnectionManagerClient: Sendable {
    public enum Event: Sendable {
        case tunnelStatusChanged(TunnelStatus)
        case isTunnelManagerLoadedChanged(Result<Void, Error>?)
        case connectedDateChanged(Date?)
        case connectionRetryAttemptChanged(Int?)
        case afterDisconnectActionChanged(AfterDisconnectAction?)
        case lastErrorChanged((any Error)?)
        case tunnelConnectingStateChanged(TunnelConnectingState?)
        case connectionInfoDataChanged(ConnectionInfoData?)
        case connectionTypeChanged(ConnectionType)
        case entryGatewayChanged(EntryGateway)
        case exitRouterChanged(ExitRouter)
        case connectionConfigChanged(ConnectionConfig)
        case isReconnectingChanged(Bool)
        case isDisconnectingChanged(Bool)
    }

    // Events
    public var observe: @Sendable () -> AsyncStream<Event> = { .never }

    // Lifecycle
    public var setup: @Sendable () async -> Void = {}

    // Connection
    public var connectDisconnect: @Sendable () async throws -> Void
    public var disconnectBeforeLogout: @Sendable () async -> Void = {}
    public var disconnectAndWaitForDisconnected: @Sendable () async -> Void = {}
    public var resetVpnProfile: @Sendable () -> Void = {}
    public var updateConnectionConfig: @Sendable (_ config: ConnectionConfig, _ forceReconnect: Bool)
        -> Void = { _, _ in }

    // State accessors
    public var tunnelStatus: @Sendable () -> TunnelStatus = { .unknown }
    public var isTunnelManagerLoaded: @Sendable () -> Result<Void, Error>? = { nil }
    public var connectedDate: @Sendable () -> Date? = { nil }
    public var connectionRetryAttempt: @Sendable () -> Int? = { nil }
    public var afterDisconnectAction: @Sendable () -> AfterDisconnectAction? = { nil }
    public var lastError: @Sendable () -> (any Error)? = { nil }
    public var tunnelConnectingState: @Sendable () -> TunnelConnectingState? = { nil }
    public var connectionInfoData: @Sendable () -> ConnectionInfoData? = { nil }
    public var connectionConfig: @Sendable () -> ConnectionConfig? = { nil }
}

extension ConnectionManagerClient: TestDependencyKey {
    public static var testValue: ConnectionManagerClient { ConnectionManagerClient() }
}

extension DependencyValues {
    public var connectionManager: ConnectionManagerClient {
        get { self[ConnectionManagerClient.self] }
        set { self[ConnectionManagerClient.self] = newValue }
    }
}
