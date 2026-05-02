import AppVersionProvider
import Combine
import ConnectionTypes
import Dependencies
import Foundation
import GRPCManagerClient
import NymVPNRpc
import TunnelStatus

@MainActor public final class GRPCManager: ObservableObject {
    @Dependency(\.grpcManager) var grpcManager

    public static let shared = GRPCManager()

    @Published public var isServing = false
    @Published public var tunnelStatus: TunnelStatus = .unknown
    @Published public var errorReason: (any Error)?
    @Published public var connectedDate: Date?
    @Published public var connectionRetryAttempt: Int?
    @Published public var tunnelConnectingState: TunnelConnectingState?
    @Published public var connectionInfoData: ConnectionInfoData?
    @Published public var networkName: String?
    @Published public var daemonVersion = "unknown"

    public var userAgent: UserAgent {
        UserAgent(
            application: AppVersionProvider.app,
            version: "\(AppVersionProvider.appVersion()) (\(daemonVersion))",
            platform: AppVersionProvider.platform,
            gitCommit: ""
        )
    }

    private init() {
        setup()
    }

    func setup() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            for await event in self.grpcManager.observe() {
                self.handle(event: event)
            }
        }
    }

    private func handle(event: GRPCManagerClient.Event) {
        switch event {
        case let .isServingChanged(value): isServing = value
        case let .tunnelStatusChanged(value): tunnelStatus = value
        case let .errorReasonChanged(value): errorReason = value
        case let .connectedDateChanged(value): connectedDate = value
        case let .connectionRetryAttemptChanged(value): connectionRetryAttempt = value
        case let .tunnelConnectingStateChanged(value): tunnelConnectingState = value
        case let .connectionInfoDataChanged(value): connectionInfoData = value
        case let .networkNameChanged(value): networkName = value
        case let .daemonVersionChanged(value): daemonVersion = value
        case .configChanged: break
        }
    }
}
