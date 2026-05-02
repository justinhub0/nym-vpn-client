#if os(iOS)
import NymVPNLib
#elseif os(macOS)
import NymVPNRpc
#endif

public struct GatewaySelectionAlgorithmConfig: Codable, Equatable, Sendable {
    public var enableGeoLocation: Bool
    public var algorithm: GatewaySelectionAlgorithm

    public init(
        enableGeoLocation: Bool = true,
        algorithm: GatewaySelectionAlgorithm = .auto
    ) {
        self.enableGeoLocation = enableGeoLocation
        self.algorithm = algorithm
    }
}

#if os(iOS)
extension GatewaySelectionAlgorithmConfig {
    public init(from sdk: NymVPNLib.GatewaySelectionAlgorithmConfig) {
        self.enableGeoLocation = sdk.enableGeoLocation
        self.algorithm = GatewaySelectionAlgorithm(from: sdk.gatewaySelectionAlgorithm)
    }

    public var sdkValue: NymVPNLib.GatewaySelectionAlgorithmConfig {
        NymVPNLib.GatewaySelectionAlgorithmConfig(
            enableGeoLocation: enableGeoLocation,
            gatewaySelectionAlgorithm: algorithm.sdkValue
        )
    }
}
#elseif os(macOS)
extension GatewaySelectionAlgorithmConfig {
    public init(from sdk: NymVPNRpc.GatewaySelectionAlgorithmConfig) {
        self.enableGeoLocation = sdk.enableGeoLocation
        self.algorithm = GatewaySelectionAlgorithm(from: sdk.gatewaySelectionAlgorithm)
    }

    public var sdkValue: NymVPNRpc.GatewaySelectionAlgorithmConfig {
        NymVPNRpc.GatewaySelectionAlgorithmConfig(
            enableGeoLocation: enableGeoLocation,
            gatewaySelectionAlgorithm: algorithm.sdkValue
        )
    }
}
#endif
