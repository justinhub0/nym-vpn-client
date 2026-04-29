import Dependencies
import DependenciesMacros
import MessageModels

// MARK: - MessagesManagerClient

@DependencyClient
public struct MessagesManagerClient: Sendable {
    // MARK: Lifecycle

    public var setup: @Sendable () async -> Void = {}

    // MARK: State observation

    public var observe: @Sendable () -> AsyncStream<Event> = { .never }

    // MARK: Message queue management

    public var processMessages: @Sendable () -> Void = {}
    public var messageDidClose: @Sendable () -> Void = {}
    public var addAndProcess: @Sendable (_ message: SnackBarMessage) -> Void = { _ in }
    public var hasMessages: @Sendable (_ priority: BannerPriority) -> Bool = { _ in false }
    public var removeMessages: @Sendable (_ priority: BannerPriority) -> Void = { _ in }

    // MARK: Banner helpers

    public var configurePassphraseBanner: @Sendable (_ ctaAction: @escaping @Sendable () -> Void) -> Void = { _ in }
    public var enqueueExpiryBanner: @Sendable (
        _ subtitle: String,
        _ ctaAction: @escaping @Sendable () -> Void,
        _ closeAction: @escaping @Sendable () -> Void
    ) -> Void = { _, _, _ in }
}

// MARK: - Event

extension MessagesManagerClient {
    public enum Event: Sendable {
        case currentMessageChanged(SnackBarMessage?)
    }
}

// MARK: - TestDependencyKey

extension MessagesManagerClient: TestDependencyKey {
    public static var testValue: MessagesManagerClient { MessagesManagerClient() }
}

// MARK: - DependencyValues

extension DependencyValues {
    public var messagesManager: MessagesManagerClient {
        get { self[MessagesManagerClient.self] }
        set { self[MessagesManagerClient.self] = newValue }
    }
}
