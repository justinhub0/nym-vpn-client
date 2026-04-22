import Dependencies
import DependenciesMacros
import Foundation
#if os(iOS)
import NymVPNLib
#endif

// MARK: - ConfigurationManagerClient

@DependencyClient
public struct ConfigurationManagerClient: Sendable {
    // MARK: Lifecycle
    public var setup: @Sendable () async throws -> Void

    // MARK: Actions
    public var updateEnv: @Sendable (_ env: Env) async -> Void
    public var updateAccountLinks: @Sendable () async -> Void

    // MARK: State observation
    public var observe: @Sendable () -> AsyncStream<Event> = { .never }

    // MARK: Synchronous reads
    public var appVersion: @Sendable () -> String = { "0.0.0" }
    public var isTestFlight: @Sendable () -> Bool = { false }
    public var isSantaClaus: @Sendable () -> Bool = { false }
    public var currentEnv: @MainActor @Sendable () -> Env = { .mainnet }
    public var debugLevel: @MainActor @Sendable () -> DebugLevel = { .info }

    #if os(iOS)
    public var networkEnv: @MainActor @Sendable () -> NymEnvironment? = { nil }
    #endif
}

// MARK: - Event

extension ConfigurationManagerClient {
    public enum Event: @unchecked Sendable {
        case accountLinksChanged(AccountLinks?)
        case isCurrentAppVersionCompatibleChanged(Bool)
        case currentEnvChanged(Env)
    }
}

// MARK: - TestDependencyKey

extension ConfigurationManagerClient: TestDependencyKey {
    public static var testValue: ConfigurationManagerClient { ConfigurationManagerClient() }
}

// MARK: - DependencyValues

extension DependencyValues {
    public var configurationManager: ConfigurationManagerClient {
        get { self[ConfigurationManagerClient.self] }
        set { self[ConfigurationManagerClient.self] = newValue }
    }
}
