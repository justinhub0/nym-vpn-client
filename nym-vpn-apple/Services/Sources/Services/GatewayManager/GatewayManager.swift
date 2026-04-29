import ConnectionTypes
import Dependencies
import Foundation
import GatewayManagerClient

@MainActor public final class GatewayManager: ObservableObject {
    @Dependency(\.gatewayManager) private var client

    public static let shared = GatewayManager()
    private init() {}

    @Published public var entry: [GatewayNode] = []
    @Published public var exit: [GatewayNode] = []
    @Published public var vpn: [GatewayNode] = []
    @Published public var entryCountries: [NymCountry] = []
    @Published public var exitCountries: [NymCountry] = []
    @Published public var vpnCountries: [NymCountry] = []

    public let countriesSupportingRegions = ["US"]

    private var observationTask: Task<Void, Never>?

    public func setup() {
        Task { await client.setup() }
        observationTask?.cancel()
        observationTask = Task { [weak self] in
            guard let self else { return }
            for await event in client.observe() {
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    switch event {
                    case .entryGatewaysChanged(let nodes): entry = nodes
                    case .exitGatewaysChanged(let nodes): exit = nodes
                    case .vpnGatewaysChanged(let nodes): vpn = nodes
                    case .entryCountriesChanged(let countries): entryCountries = countries
                    case .exitCountriesChanged(let countries): exitCountries = countries
                    case .vpnCountriesChanged(let countries): vpnCountries = countries
                    }
                }
            }
        }
    }

    // MARK: - Query delegation

    public func userFriendlyTitle(with gateway: EntryGateway) -> String? {
        client.userFriendlyTitleForEntry(gateway)
    }

    public func userFriendlyTitle(with router: ExitRouter) -> String? {
        client.userFriendlyTitleForExit(router)
    }

    public func countryCode(with gateway: EntryGateway) -> String? {
        client.countryCodeForEntry(gateway)
    }

    public func countryCode(with router: ExitRouter) -> String? {
        client.countryCodeForExit(router)
    }

    public func containsQuic(with gateway: EntryGateway) -> Bool {
        client.containsQuic(gateway)
    }

    public func containsStreaming(with router: ExitRouter) -> Bool {
        client.containsStreaming(router)
    }

    public func localizedCountry(with countryCode: String?) -> NymCountry? {
        client.localizedCountry(countryCode)
    }

    public func shouldDisplayRegion(with countryCode: String) -> Bool {
        client.shouldDisplayRegion(countryCode)
    }

    public func moniker(with gatewayId: String?) -> String? {
        client.moniker(gatewayId)
    }

    public func gateway(with gatewayId: String?, gatewayType: NodeType) -> GatewayNode? {
        client.gatewayByIdAndType(gatewayId, gatewayType)
    }

    public func country(with code: String, gatewayType: NodeType) -> NymCountry? {
        client.countryByCodeAndType(code, gatewayType)
    }

    public func country(with gatewayId: String?, nodeType: NodeType) -> NymCountry? {
        client.countryByIdAndType(gatewayId, nodeType)
    }
}
