#if os(iOS)
import Dependencies
import DependenciesMacros
import Foundation
import ConnectionTypes
import TunnelStatus

public struct TunnelID: Hashable, Sendable {
    public let name: String

    public init(_ name: String) {
        self.name = name
    }
}

@DependencyClient
public struct TunnelsManagerClient: Sendable {
    public enum Event: Sendable {
        case isTunnelManagerLoadedChanged(Result<Void, Error>?)
        case activeTunnelChanged(TunnelID?)
        case tunnelStatusChanged(TunnelID, TunnelStatus)
        case tunnelRetryAttemptChanged(Int?)
        case tunnelAfterDisconnectActionChanged(AfterDisconnectAction?)
        case tunnelLastErrorChanged((any Error)?)
        case tunnelConnectingStateChanged(TunnelConnectingState?)
        case tunnelConnectionInfoDataChanged(ConnectionInfoData?)
        case lastErrorChanged((any Error)?)
    }

    // Events
    public var observe: @Sendable () -> AsyncStream<Event> = { .never }

    // Operations
    public var loadTunnels: @Sendable () async throws -> Void
    public var addUpdate: @Sendable (MixnetConfig, Bool) async throws -> TunnelID
    public var connect: @Sendable (TunnelID) async throws -> Void
    public var disconnect: @Sendable (TunnelID) -> Void = { _ in }
    public var resetVpnProfile: @Sendable () -> Void = {}
    public var disableOnDemandAndSave: @Sendable (TunnelID) async throws -> Void

    // State accessors
    public var isTunnelManagerLoaded: @Sendable () -> Result<Void, Error>? = { nil }
    public var activeTunnelID: @Sendable () -> TunnelID? = { nil }
    public var lastError: @Sendable () -> (any Error)? = { nil }
    public var tunnelStatus: @Sendable (TunnelID) -> TunnelStatus = { _ in .unknown }
    public var connectedDate: @Sendable (TunnelID) -> Date? = { _ in nil }
    public var tunnelRetryAttempt: @Sendable () -> Int? = { nil }
    public var tunnelAfterDisconnectAction: @Sendable () -> AfterDisconnectAction? = { nil }
    public var tunnelConnectingState: @Sendable () -> TunnelConnectingState? = { nil }
    public var tunnelConnectionInfoData: @Sendable () -> ConnectionInfoData? = { nil }
    public var currentMixnetConfig: @Sendable (TunnelID) -> MixnetConfig? = { _ in nil }
}

extension TunnelsManagerClient: TestDependencyKey {
    public static var testValue: TunnelsManagerClient { TunnelsManagerClient() }
}

extension DependencyValues {
    public var tunnelsManager: TunnelsManagerClient {
        get { self[TunnelsManagerClient.self] }
        set { self[TunnelsManagerClient.self] = newValue }
    }
}
#endif
