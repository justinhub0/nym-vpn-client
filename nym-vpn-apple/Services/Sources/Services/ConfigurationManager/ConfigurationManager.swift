import ConfigurationManagerClient
import Dependencies
import Foundation
#if os(iOS)
import NymVPNLib
#endif

@MainActor public final class ConfigurationManager: ObservableObject {
    @Dependency(\.configurationManager) private var client

    public static let shared = ConfigurationManager()

    public var environmentDidChange: (() -> Void)?

    @Published public var isCurrentAppVersionCompatible = true
    public var accountLinks: AccountLinks?

    public var currentEnvString: String { client.currentEnv().rawValue }
    public var appVersion: String { client.appVersion() }
    public var isTestFlight: Bool { client.isTestFlight() }
    public var isSantaClaus: Bool { client.isSantaClaus() }
    public var debugLevel: DebugLevel { client.debugLevel() }

    #if os(iOS)
    public var networkEnv: NymEnvironment? { client.networkEnv() }
    #endif

    private var eventsTask: Task<Void, Never>?

    private init() {}

    public func setup() async throws {
        try await client.setup()

        eventsTask = Task { [weak self] in
            guard let self else { return }
            for await event in client.observe() {
                guard !Task.isCancelled else { break }
                await MainActor.run {
                    switch event {
                    case let .accountLinksChanged(links):
                        self.accountLinks = links
                    case let .isCurrentAppVersionCompatibleChanged(compatible):
                        self.isCurrentAppVersionCompatible = compatible
                    case .currentEnvChanged:
                        self.environmentDidChange?()
                    }
                }
            }
        }
    }

    public func updateEnv(to env: Env) {
        Task { await client.updateEnv(env) }
    }

    public func updateAccountLinks() {
        Task { await client.updateAccountLinks() }
    }
}

