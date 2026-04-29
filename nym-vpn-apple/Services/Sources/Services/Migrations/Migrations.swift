import Dependencies
import MigrationsClient

@MainActor public final class Migrations {
    @Dependency(\.migrationsClient) private var client

    public static let shared = Migrations()
    private init() {}

    public func setup() {
        Task { await client.setup() }
    }
}
