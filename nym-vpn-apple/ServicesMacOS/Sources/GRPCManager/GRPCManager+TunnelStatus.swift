import ErrorReason
import NymVPNRpc

#if os(macOS)
extension ErrorReason {
    init(with tunnelStateError: ErrorStateReason) {
        switch tunnelStateError {
        case .setFirewallPolicy:
            self = .setFirewallPolicy
        case .setRouting:
            self = .setRouting
        case .sameEntryAndExitGateway:
            self = .sameEntryAndExitGateway
        case .invalidEntryGatewayCountry:
            self = .invalidEntryGatewayCountry
        case .setDns:
            self = .setDns
        case .tunDevice:
            self = .tunDevice
        case .tunnelProvider:
            self = .tunnelProvider
        case .ipv6Unavailable:
            self = .ipv6Unavailable
        case .invalidExitGatewayCountry:
            self = .invalidExitGatewayCountry
        case .invalidEntryGatewayIdentity:
            self = .invalidEntryGatewayIdentity
        case .invalidExitGatewayIdentity:
            self = .invalidExitGatewayIdentity
        case .bandwidthExceeded:
            self = .bandwidthExceeded
        case .inactiveSubscription:
            self = .inactiveSubscription
        case .inactiveAccount:
            self = .inactiveAccount
        case .maxDevicesReached:
            self = .maxDevicesReached
        case .deviceTimeOutOfSync:
            self = .deviceTimeOutOfSync
        case .deviceLoggedOut:
            self = .deviceLoggedOut
        case .internal:
            self = .internalUnknown
        case .credentialWastedOnEntryGateway:
            self = .credentialWastedOnEntryGateway
        case .credentialWastedOnExitGateway:
            self = .credentialWastedOnExitGateway
        case .performantEntryGatewayUnavailable:
            self = .performantEntryGatewayUnavailable
        case .performantExitGatewayUnavailable:
            self = .performantExitGatewayUnavailable
        case .needFullDiskPermissions:
            self = .needFullDiskPermissions
        case .splitTunnel:
            self = .splitTunnel
        }
    }
}
#endif
