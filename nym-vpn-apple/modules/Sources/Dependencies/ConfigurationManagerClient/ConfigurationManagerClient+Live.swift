import AppSettingsCore
import Foundation
import Dependencies
import Logging
import Sharing
#if os(iOS)
import AppVersionProvider
import NymVPNLib
#elseif os(macOS)
import GRPCManagerClient
#endif
import Constants

// MARK: - DependencyKey

extension ConfigurationManagerClient: DependencyKey {
    public static var liveValue: ConfigurationManagerClient {
        let manager = ConfigurationStateManager.shared
        var client = ConfigurationManagerClient(
            setup: { try await manager.setup() },
            updateEnv: { env in await manager.updateEnv(to: env) },
            updateAccountLinks: { await manager.updateAccountLinks() },
            observe: { manager.makeEventStream() },
            appVersion: { manager.appVersion },
            isTestFlight: { manager.isTestFlight },
            isSantaClaus: { manager.isSantaClaus },
            currentEnv: { manager.currentEnv },
            debugLevel: { manager.debugLevel }
        )
        #if os(iOS)
        client.networkEnv = { manager.networkEnv }
        #endif
        return client
    }
}

// MARK: - ConfigurationStateManager

@MainActor
private final class ConfigurationStateManager {
    static let shared = ConfigurationStateManager()

    // MARK: Dependencies

    #if os(macOS)
    @Dependency(\.grpcManager) private var grpcManager
    #endif

    // MARK: Shared state

    @Shared(.currentEnv) private var currentEnvString
    @Shared(.isCredentialImported) private var isCredentialImported
    @Shared(.isErrorReportingOn) private var isErrorReportingOn
    @Shared(.isStatisticsEnabled) private var isStatisticsEnabled
    @Shared(.isDebugLogsOn) private var isDebugLogsOn

    // MARK: Local state

    private let logger = Logger(label: "ConfigurationManager")
    private var lastCompatibleAppVersion: String?
    private var lastCompatibleCoreVersion: String?

    private var isCurrentAppVersionCompatible = true {
        didSet {
            guard isCurrentAppVersionCompatible != oldValue else { return }
            broadcast(.isCurrentAppVersionCompatibleChanged(isCurrentAppVersionCompatible))
        }
    }

    private var accountLinks: AccountLinks? {
        didSet { broadcast(.accountLinksChanged(accountLinks)) }
    }

    #if os(iOS)
    private(set) var networkEnv: NymEnvironment?
    #endif

    // MARK: Subscribers

    private var subscribers: [UUID: AsyncStream<ConfigurationManagerClient.Event>.Continuation] = [:]

    // MARK: Public interface

    let isTestFlight = Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
    let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"

    var currentEnv: Env { Env(rawValue: currentEnvString) ?? .mainnet }

    nonisolated var isSantaClaus: Bool {
        let isCI: Bool = {
            guard let flag = Bundle.main.object(forInfoDictionaryKey: "IsCiBuild") as? String else { return false }
            return flag.lowercased() == "true"
        }()
        return isTestFlight || isCI
    }

    var debugLevel: DebugLevel { isDebugLogsOn ? .debug : .info }

    // MARK: Init

    private init() {}

    // MARK: Setup

    func setup() async throws {
        try await configure()

        Task { [weak self] in
            guard let self else { return }
            var lastValue = isCredentialImported
            for await newValue in $isCredentialImported.publisher.values {
                defer { lastValue = newValue }
                guard newValue != lastValue else { continue }
                await updateAccountLinks()
            }
        }
    }

    // MARK: Actions

    func updateEnv(to env: Env) async {
        $currentEnvString.withLock { $0 = env.rawValue }
        broadcast(.currentEnvChanged(env))
        do {
            #if os(macOS)
            try await grpcManager.switchEnvironment(env.rawValue)
            #endif
            try await configure()
        } catch {
            logger.error("Failed to set env to \(env.rawValue): \(error.localizedDescription)")
        }
    }

    func updateAccountLinks() async {
        let locale = Locale.current.language.languageCode?.identifier.lowercased() ?? "en"
        do {
            #if os(iOS)
            let accountId = try? await NymVpnAccountStorage(
                dataDir: dataFolderURL().path(),
                environment: networkEnv ?? (try .newWithMainnetFallback())
            ).getAccountIdentity()
            guard let links = try await networkEnv?.accountLinks(locale: locale, accountId: accountId) else {
                return
            }
            accountLinks = AccountLinks(account: links.account, signIn: links.signIn, signUp: links.signUp)
            #elseif os(macOS)
            let links = try await grpcManager.accountLinks(locale)
            if let si = links.signIn, !si.isEmpty, let su = links.signUp, !su.isEmpty {
                accountLinks = AccountLinks(account: links.account, signIn: si, signUp: su)
            } else {
                accountLinks = nil
            }
            #endif
        } catch {
            logger.error("Failed to fetch account links: \(error.localizedDescription)")
        }
    }

    // MARK: Event streaming

    nonisolated func makeEventStream() -> AsyncStream<ConfigurationManagerClient.Event> {
        AsyncStream { continuation in
            Task { @MainActor in
                let id = UUID()
                self.subscribers[id] = continuation
                continuation.onTermination = { [weak self] _ in
                    Task { @MainActor in self?.subscribers.removeValue(forKey: id) }
                }
            }
        }
    }
}

// MARK: - Private helpers

private extension ConfigurationStateManager {
    func configure() async throws {
        #if os(iOS)
        do {
            networkEnv = try await NymEnvironment.newWithCacheDir(
                cacheDir: configFolderURL().path(),
                networkName: currentEnvString,
                userAgent: .appUserAgent
            )
            logger.info("Configured environment: \(currentEnvString)")
        } catch {
            logger.error("Failed to initialize environment: \(currentEnvString). Error: \(error)")
        }
        #elseif os(macOS)
        try? await grpcManager.updateErrorReporting(isErrorReportingOn)
        try? await grpcManager.updateNetworkStatistics(isStatisticsEnabled)
        #endif
        await updateAccountLinks()
        await updateCompatibilityVersions()
        logger.info("🛜 env: \(currentEnvString)")
    }

    func updateCompatibilityVersions() async {
        #if os(iOS)
        let versions = await networkEnv?.networkCompatibility()
        lastCompatibleAppVersion = versions?.ios
        lastCompatibleCoreVersion = versions?.core
        #elseif os(macOS)
        do {
            let versions = try await grpcManager.fetchCompatibleVersions()
            lastCompatibleAppVersion = versions.macOS
            lastCompatibleCoreVersion = versions.core
        } catch {
            logger.error("Failed to update compatibility versions: \(error.localizedDescription)")
        }
        #endif
        if let lastCompatibleAppVersion {
            isCurrentAppVersionCompatible = appVersion.compare(
                lastCompatibleAppVersion,
                options: .numeric
            ) != .orderedAscending
        }
    }

    func broadcast(_ event: ConfigurationManagerClient.Event) {
        for continuation in subscribers.values {
            continuation.yield(event)
        }
    }

    // MARK: Path helpers (inlined from PathManager to avoid Services dependency)

    func dataFolderURL() throws -> URL {
        guard let url = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: Constants.groupID.rawValue)?
            .appendingPathComponent("Data")
        else {
            throw URLError(.fileDoesNotExist)
        }
        if !FileManager.default.fileExists(atPath: url.path()) {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    func configFolderURL() throws -> URL {
        try dataFolderURL().appendingPathComponent("Config")
    }
}
