public enum TunnelConnectingState: Int, Codable, Sendable {
    case resolvingApiAddresses
    case awaitingAccountReadiness
    case refreshingGateways
    case selectingGateways
    case registeringWithGateways
    case connectingTunnel
    case unrecognized

    public var localizedStringKey: String {
        "tunnelConnectingState.\(self)"
    }
}
