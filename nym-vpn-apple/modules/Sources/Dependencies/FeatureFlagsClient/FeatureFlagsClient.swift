import Dependencies
import DependenciesMacros

// MARK: - FeatureFlagsClient

@DependencyClient
public struct FeatureFlagsClient: Sendable {
    // MARK: Lifecycle

    public var setup: @Sendable () async -> Void = {}

    // MARK: State observation

    public var observe: @Sendable () -> AsyncStream<Event> = { .never }
}

// MARK: - Event

extension FeatureFlagsClient {
    public enum Event: Sendable {
        case isMixnetTuningEnabledChanged(Bool)
    }
}

// MARK: - TestDependencyKey

extension FeatureFlagsClient: TestDependencyKey {
    public static var testValue: FeatureFlagsClient { FeatureFlagsClient() }
}

// MARK: - DependencyValues

extension DependencyValues {
    public var featureFlagsClient: FeatureFlagsClient {
        get { self[FeatureFlagsClient.self] }
        set { self[FeatureFlagsClient.self] = newValue }
    }
}
