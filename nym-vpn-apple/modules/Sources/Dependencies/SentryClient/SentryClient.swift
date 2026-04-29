import Dependencies
import DependenciesMacros

// MARK: - SentryClient

@DependencyClient
public struct SentryClient: Sendable {
    // MARK: Lifecycle

    public var setup: @Sendable () async -> Void = {}
}

// MARK: - TestDependencyKey

extension SentryClient: TestDependencyKey {
    public static var testValue: SentryClient { SentryClient() }
}

// MARK: - DependencyValues

extension DependencyValues {
    public var sentryClient: SentryClient {
        get { self[SentryClient.self] }
        set { self[SentryClient.self] = newValue }
    }
}
