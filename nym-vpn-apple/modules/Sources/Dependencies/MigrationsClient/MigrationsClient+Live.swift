import AppSettingsCore
import ConfigurationManagerClient
import Dependencies
import Sharing

// MARK: - DependencyKey

extension MigrationsClient: DependencyKey {
    public static var liveValue: MigrationsClient {
        MigrationsClient(
            setup: { await MainActor.run { MigrationsStateManager.shared.setup() } }
        )
    }
}

// MARK: - MigrationsStateManager

@MainActor private final class MigrationsStateManager {
    static let shared = MigrationsStateManager()

    @Dependency(\.configurationManager)
    private var configurationManager
    @Shared(.currentEnv)
    private var currentEnv

    private init() {}

    func setup() {
        migrateToMainnet()
    }

    private func migrateToMainnet() {
        guard currentEnv != "mainnet",
              !configurationManager.isSantaClaus()
        else { return }
        $currentEnv.withLock { $0 = "mainnet" }
    }
}
