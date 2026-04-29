import Dependencies
import SentryClient

@MainActor public final class SentryManager {
    @Dependency(\.sentryClient) private var client

    public static let shared = SentryManager()
    private init() {}

    public func setup() {
        Task { await client.setup() }
    }
}
