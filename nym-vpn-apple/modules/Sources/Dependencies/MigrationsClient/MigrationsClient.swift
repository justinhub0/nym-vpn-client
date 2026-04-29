import Dependencies
import DependenciesMacros

// MARK: - MigrationsClient

@DependencyClient
public struct MigrationsClient: Sendable {
    // MARK: Lifecycle

    public var setup: @Sendable () async -> Void = {}
}

// MARK: - TestDependencyKey

extension MigrationsClient: TestDependencyKey {
    public static var testValue: MigrationsClient { MigrationsClient() }
}

// MARK: - DependencyValues

extension DependencyValues {
    public var migrationsClient: MigrationsClient {
        get { self[MigrationsClient.self] }
        set { self[MigrationsClient.self] = newValue }
    }
}
