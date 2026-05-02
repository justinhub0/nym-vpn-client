import Foundation
import Network
import AppSettings
import Constants
import ConnectionTypes
import CredentialsManager
#if os(iOS)
import AppVersionProvider
import ConfigurationManager
import NymVPNLib
#endif

public struct MixnetConfig: Codable, Equatable {
#if os(iOS)
    let configPath: String
    let dataPath: String
    let customDns: [IpAddr]
#endif
    public let entryGateway: EntryGateway
    public let exitRouter: ExitRouter
    public let isTwoHopEnabled: Bool
    public let isQuicEnabled: Bool
    public let isLewesEnabled: Bool
    public let isAdBlockingEnabled: Bool
    public let isErrorReportingEnabled: Bool
    public let isStatisticsEnabled: Bool
    public let isLanBypassEnabled: Bool
    public let mixnetTuning: MixnetTuningConfig
    public let gatewaySelectionAlgorithmConfig: ConnectionTypes.GatewaySelectionAlgorithmConfig

    public var name = "NymVPN Mixnet"
#if os(iOS)
    public init(
        entryGateway: EntryGateway,
        exitRouter: ExitRouter,
        configPath: String,
        dataPath: String,
        customDns: [IpAddr],
        mixnetTuning: MixnetTuningConfig,
        isErrorReportingEnabled: Bool,
        isStatisticsEnabled: Bool,
        isQuicEnabled: Bool,
        isLanBypassEnabled: Bool,
        isLewesEnabled: Bool,
        isAdBlockingEnabled: Bool,
        isTwoHopEnabled: Bool = false,
        gatewaySelectionAlgorithmConfig: ConnectionTypes.GatewaySelectionAlgorithmConfig = ConnectionTypes.GatewaySelectionAlgorithmConfig(),
        name: String = "NymVPN Mixnet"
    ) {
        self.entryGateway = entryGateway
        self.exitRouter = exitRouter
        self.configPath = configPath
        self.dataPath = dataPath
        self.customDns = customDns
        self.mixnetTuning = mixnetTuning
        self.isErrorReportingEnabled = isErrorReportingEnabled
        self.isStatisticsEnabled = isStatisticsEnabled
        self.isQuicEnabled = isQuicEnabled
        self.isLanBypassEnabled = isLanBypassEnabled
        self.isTwoHopEnabled = isTwoHopEnabled
        self.isLewesEnabled = isLewesEnabled
        self.isAdBlockingEnabled = isAdBlockingEnabled
        self.gatewaySelectionAlgorithmConfig = gatewaySelectionAlgorithmConfig
        self.name = name
    }
#endif
}

#if os(iOS)
// MARK: - VpnConfig -
extension MixnetConfig {
    public func asVpnConfig(tunProvider: OsTunProvider) throws -> VpnConfig {
        VpnConfig(
            configDir: configPath,
            dataDir: dataPath,
            entryGateway: entryGateway.entryPoint,
            exitRouter: exitRouter.exitPoint,
            enableTwoHop: isTwoHopEnabled,
            enableBridges: isQuicEnabled,
            enableLewesProtocol: isLewesEnabled,
            residentialExit: false,
            enableAdBlocking: isAdBlockingEnabled,
            frontingMode: .onRetry,
            customDns: customDns,
            mixnetTraffic: mixnetTuning.mixnetTrafficConfig(),
            networkStats: nil,
            gatewaySelectionAlgorithmConfig: gatewaySelectionAlgorithmConfig.sdkValue,
            userAgent: .appUserAgent,
            tunProvider: tunProvider
        )
    }
}
#endif

// MARK: - Codable
extension MixnetConfig {
    enum CodingKeys: String, CodingKey {
#if os(iOS)
        case configPath, dataPath, customDns
#endif
        case entryGateway, exitRouter, isTwoHopEnabled, isQuicEnabled, isLewesEnabled,
             isAdBlockingEnabled, isErrorReportingEnabled, isStatisticsEnabled,
             isLanBypassEnabled, mixnetTuning, gatewaySelectionAlgorithmConfig, name
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
#if os(iOS)
        self.configPath = try c.decode(String.self, forKey: .configPath)
        self.dataPath = try c.decode(String.self, forKey: .dataPath)
        self.customDns = try c.decode([IpAddr].self, forKey: .customDns)
#endif
        self.entryGateway = try c.decode(EntryGateway.self, forKey: .entryGateway)
        self.exitRouter = try c.decode(ExitRouter.self, forKey: .exitRouter)
        self.isTwoHopEnabled = try c.decode(Bool.self, forKey: .isTwoHopEnabled)
        self.isQuicEnabled = try c.decode(Bool.self, forKey: .isQuicEnabled)
        self.isLewesEnabled = try c.decode(Bool.self, forKey: .isLewesEnabled)
        self.isAdBlockingEnabled = try c.decode(Bool.self, forKey: .isAdBlockingEnabled)
        self.isErrorReportingEnabled = try c.decode(Bool.self, forKey: .isErrorReportingEnabled)
        self.isStatisticsEnabled = try c.decode(Bool.self, forKey: .isStatisticsEnabled)
        self.isLanBypassEnabled = try c.decode(Bool.self, forKey: .isLanBypassEnabled)
        self.mixnetTuning = try c.decode(MixnetTuningConfig.self, forKey: .mixnetTuning)
        self.gatewaySelectionAlgorithmConfig = try c.decodeIfPresent(
            ConnectionTypes.GatewaySelectionAlgorithmConfig.self,
            forKey: .gatewaySelectionAlgorithmConfig
        ) ?? ConnectionTypes.GatewaySelectionAlgorithmConfig()
        self.name = try c.decodeIfPresent(String.self, forKey: .name) ?? "NymVPN Mixnet"
    }
}

// MARK: - JSON -
extension MixnetConfig {
    // TODO: inject JSONEncoder + JSONDecoder
    public func toJson() -> String? {
        let encoder = JSONEncoder()
        guard let jsonData = try? encoder.encode(self) else { return nil }
        return String(data: jsonData, encoding: .utf8)
    }

    public static func from(jsonString: String) -> MixnetConfig? {
        let decoder = JSONDecoder()
        guard let jsonData = jsonString.data(using: .utf8) else { return nil }
        return try? decoder.decode(MixnetConfig.self, from: jsonData)
    }
}
