import Dependencies
import DependenciesMacros

// MARK: - NotificationsClient

@DependencyClient
public struct NotificationsClient: Sendable {
    // MARK: Lifecycle

    public var setup: @Sendable () async -> Void = {}

    // MARK: State observation

    public var observe: @Sendable () -> AsyncStream<Event> = { .never }
}

// MARK: - Event

extension NotificationsClient {
    public enum Event: Sendable {
        case permissionGrantedChanged(Bool)
    }
}

// MARK: - TestDependencyKey

extension NotificationsClient: TestDependencyKey {
    public static var testValue: NotificationsClient { NotificationsClient() }
}

// MARK: - DependencyValues

extension DependencyValues {
    public var notificationsManager: NotificationsClient {
        get { self[NotificationsClient.self] }
        set { self[NotificationsClient.self] = newValue }
    }
}
