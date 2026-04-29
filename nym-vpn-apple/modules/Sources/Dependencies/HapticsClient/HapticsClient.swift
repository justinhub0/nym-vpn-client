import Dependencies
import DependenciesMacros

// MARK: - HapticsClient

@DependencyClient
public struct HapticsClient: Sendable {
    public var softImpact: @Sendable () -> Void = {}
    public var impact: @Sendable () -> Void = {}
    public var success: @Sendable () -> Void = {}
    public var error: @Sendable () -> Void = {}
    public var warning: @Sendable () -> Void = {}
}

// MARK: - TestDependencyKey

extension HapticsClient: TestDependencyKey {
    public static var testValue: HapticsClient { HapticsClient() }
}

// MARK: - DependencyValues

extension DependencyValues {
    public var hapticsClient: HapticsClient {
        get { self[HapticsClient.self] }
        set { self[HapticsClient.self] = newValue }
    }
}
