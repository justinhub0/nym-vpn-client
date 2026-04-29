import ConnectionTypes
import Dependencies
import DependenciesMacros

// MARK: - GatewayManagerClient

@DependencyClient
public struct GatewayManagerClient: Sendable {
    // MARK: Lifecycle

    public var setup: @Sendable () async -> Void = {}

    // MARK: State observation

    public var observe: @Sendable () -> AsyncStream<Event> = { .never }

    // MARK: Synchronous reads — country lookups

    public var localizedCountry: @Sendable (_ code: String?) -> NymCountry? = { _ in nil }
    public var shouldDisplayRegion: @Sendable (_ countryCode: String) -> Bool = { _ in false }

    // MARK: Synchronous reads — gateway queries

    public var moniker: @Sendable (_ gatewayId: String?) -> String? = { _ in nil }
    public var gatewayByIdAndType: @MainActor @Sendable (_ id: String?, _ type: NodeType)
        -> GatewayNode? = { _, _ in nil }
    public var countryByCodeAndType: @MainActor @Sendable (_ code: String, _ type: NodeType)
        -> NymCountry? = { _, _ in nil }
    public var countryByIdAndType: @MainActor @Sendable (_ id: String?, _ type: NodeType)
        -> NymCountry? = { _, _ in nil }

    // MARK: Synchronous reads — EntryGateway helpers

    public var userFriendlyTitleForEntry: @Sendable (_ gateway: EntryGateway) -> String? = { _ in nil }
    public var countryCodeForEntry: @Sendable (_ gateway: EntryGateway) -> String? = { _ in nil }
    public var containsQuic: @Sendable (_ gateway: EntryGateway) -> Bool = { _ in false }

    // MARK: Synchronous reads — ExitRouter helpers

    public var userFriendlyTitleForExit: @Sendable (_ router: ExitRouter) -> String? = { _ in nil }
    public var countryCodeForExit: @Sendable (_ router: ExitRouter) -> String? = { _ in nil }
    public var containsStreaming: @Sendable (_ router: ExitRouter) -> Bool = { _ in false }
}

// MARK: - Event

extension GatewayManagerClient {
    public enum Event: Sendable {
        case entryGatewaysChanged([GatewayNode])
        case exitGatewaysChanged([GatewayNode])
        case vpnGatewaysChanged([GatewayNode])
        case entryCountriesChanged([NymCountry])
        case exitCountriesChanged([NymCountry])
        case vpnCountriesChanged([NymCountry])
    }
}

// MARK: - TestDependencyKey

extension GatewayManagerClient: TestDependencyKey {
    public static var testValue: GatewayManagerClient { GatewayManagerClient() }
}

// MARK: - DependencyValues

extension DependencyValues {
    public var gatewayManager: GatewayManagerClient {
        get { self[GatewayManagerClient.self] }
        set { self[GatewayManagerClient.self] = newValue }
    }
}
