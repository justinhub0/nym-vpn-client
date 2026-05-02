import AppSettingsCore
import ConfigurationManagerClient
import ConnectionTypes
import Constants
import Dependencies
import Foundation
import Logging
import Sharing
#if os(iOS)
import NymVPNLib
#elseif os(macOS)
import ErrorReason
import GRPCManagerClient
#endif

// MARK: - DependencyKey

extension CredentialsManagerClient: DependencyKey {
    public static var liveValue: CredentialsManagerClient {
        let manager = CredentialsStateManager.shared
        return CredentialsManagerClient(
            observe: { manager.makeEventStream() },
            setup: { await manager.setup() },
            addCredential: { try await manager.addCredential($0) },
            createMnemonic: { try await manager.createMnemonic() },
            mnemonic: { try await manager.mnemonic() },
            registerAccount: { try await manager.registerAccount() },
            removeCredential: { try await manager.removeCredential() },
            isAccountValid: { await manager.isAccountValid() },
            isAccountActive: { manager.isAccountActive() },
            updateAccountSummary: { await manager.updateAccountSummary() },
            waitUntilActive: { await manager.waitUntilActive() },
            privyLogin: { try await manager.privyLogin(kind: $0) },
            storeDeeplink: { try await manager.storeDeeplink(callbackURLString: $0) },
            autologin: { try await manager.autologin(kind: $0) },
            handleSubscriptionPayment: { try await manager.handleSubscriptionPayment() },
            isValidCredentialImported: { manager.isValidCredentialImported },
            accountToken: { manager.accountToken },
            accountSummary: { manager.accountSummary },
            accountSummaryFetchFailed: { manager.accountSummaryFetchFailed },
            accountIdentifier: { manager.accountIdentifier },
            deviceIdentifier: { manager.deviceIdentifier }
        )
    }
}

// MARK: - CredentialsStateManager

@MainActor private final class CredentialsStateManager {
    static let shared = CredentialsStateManager()

    init() {}

    // MARK: Dependencies

    #if os(iOS)
    @Dependency(\.configurationManager)
    private var configurationManager
    #elseif os(macOS)
    @Dependency(\.grpcManager)
    private var grpcManager
    #endif

    // MARK: Shared state

    @Shared(.isCredentialImported)
    @ObservationIgnored var isCredentialImported
    @Shared(.accountToken)
    @ObservationIgnored var accountToken
    @Shared(.expiryWarningDismissedAt)
    @ObservationIgnored var expiryWarningDismissedAt
    @Shared(.expirySoonDismissedAt)
    @ObservationIgnored var expirySoonDismissedAt

    // MARK: In-memory state

    private let logger = Logger(label: "CredentialsStateManager")
    private var didSetup = false
    private(set) var accountSummary: AccountSummary?
    private(set) var accountSummaryFetchFailed: Bool = false
    private(set) var accountIdentifier: String?
    private(set) var deviceIdentifier: String?
    private var isUpdatingAccountSummary = false
    private var subscribers: [UUID: AsyncStream<CredentialsManagerClient.Event>.Continuation] = [:]

    // MARK: Computed state

    var isValidCredentialImported: Bool { isCredentialImported }

    #if os(iOS)
    private var deeplinks: NymDeeplinks?
    #endif

    // MARK: Event streaming

    nonisolated func makeEventStream() -> AsyncStream<CredentialsManagerClient.Event> {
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

    // MARK: Lifecycle

    func setup() async {
        guard !didSetup else { return }
        didSetup = true
        #if os(macOS)
        startGRPCManagerObservation()
        #endif
        await checkCredentialImport()
    }

    // MARK: Credential management

    func addCredential(_ credential: String) async throws {
        #if os(iOS)
        let env = try configurationManager.networkEnv() ?? .newWithMainnetFallback()
        try await NymVpnAccountStorage(
            dataDir: try dataFolderURL().path(),
            environment: env
        ).login(request: .vpn(mnemonic: credential))
        #elseif os(macOS)
        do {
            try await grpcManager.storeAccount(.vpn(mnemonic: credential))
        } catch GRPCConnectionError.notConnected {
            throw CredentialsClientError.daemonNotConnected
        }
        #endif
        await checkCredentialImport()
    }

    func createMnemonic() async throws {
        #if os(iOS)
        let env = try configurationManager.networkEnv() ?? .newWithMainnetFallback()
        try await NymVpnAccountStorage(
            dataDir: try dataFolderURL().path(),
            environment: env
        ).createAccount()
        await checkCredentialImport()
        #endif
    }

    func mnemonic() async throws -> String {
        #if os(iOS)
        let env = try configurationManager.networkEnv() ?? .newWithMainnetFallback()
        return try await NymVpnAccountStorage(
            dataDir: try dataFolderURL().path(),
            environment: env
        ).getStoredMnemonic()
        #elseif os(macOS)
        return ""
        #endif
    }

    func registerAccount() async throws {
        #if os(iOS)
        let env = try configurationManager.networkEnv() ?? .newWithMainnetFallback()
        let result = try await NymVpnAccountStorage(
            dataDir: try dataFolderURL().path(),
            environment: env
        ).registerAccount()
        $accountToken.withLock { $0 = result.accountToken }
        await checkCredentialImport()
        #endif
    }

    func removeCredential() async throws {
        #if os(iOS)
        let env = try configurationManager.networkEnv() ?? .newWithMainnetFallback()
        try await NymVpnAccountStorage(
            dataDir: try dataFolderURL().path(),
            environment: env
        ).forgetAccount()
        #elseif os(macOS)
        try await grpcManager.forgetAccount()
        #endif
        await checkCredentialImport()
        $accountToken.withLock { $0 = nil }
        let previousSummary = accountSummary
        accountSummary = nil
        if previousSummary != nil {
            broadcast(.accountSummaryChanged(nil))
        }
        updateAccountSummaryFetchFailed(false)
    }

    // MARK: Account

    func isAccountValid() async -> Bool {
        if isAccountActive() {
            return true
        }
        await updateAccountSummary()
        return isAccountActive()
    }

    func isAccountActive() -> Bool {
        guard let accountSummary else { return isAccountSubscriptionDateValid() }
        return accountSummary.isActive
    }

    func updateAccountSummary() async {
        guard !isUpdatingAccountSummary else { return }
        if accountSummary != nil, isAccountActive() {
            return
        }
        isUpdatingAccountSummary = true
        defer { isUpdatingAccountSummary = false }

        let delays: [Duration] = [.zero, .seconds(2), .seconds(6), .seconds(8), .seconds(10)]
        for delay in delays {
            if delay != .zero { try? await Task.sleep(for: delay) }
            await fetchAccountSummary()
            if accountSummary != nil { break }
        }
        resetExpiryDismissalsIfNeeded()
    }

    func waitUntilActive() async {
        guard !isUpdatingAccountSummary else { return }
        isUpdatingAccountSummary = true
        defer { isUpdatingAccountSummary = false }

        let delays: [Duration] = [.zero, .seconds(2), .seconds(4), .seconds(6), .seconds(10)]
        for delay in delays {
            if delay != .zero { try? await Task.sleep(for: delay) }
            await fetchAccountSummary()
            if accountSummary?.isActive == true { break }
        }
        resetExpiryDismissalsIfNeeded()
    }

    // MARK: Deeplinks

    func privyLogin(kind: NymDeeplinkKind) async throws -> String? {
        let locale = Locale.current.language.languageCode?.identifier.lowercased() ?? "en"
        let name = "default"
        #if os(iOS)
        guard let networkEnv = configurationManager.networkEnv() else { return nil }
        deeplinks = NymDeeplinks(networkEnv: networkEnv)
        return try await deeplinks?.getDeeplink(
            params: .init(
                client: .mobile,
                locale: locale,
                kind: kind.deeplinkKind,
                name: name
            )
        )
        #elseif os(macOS)
        return try await grpcManager.privyLogin(locale: locale, name: name, kind: kind)
        #endif
    }

    func storeDeeplink(callbackURLString: String) async throws {
        #if os(iOS)
        guard let deeplinks, let networkEnv = configurationManager.networkEnv() else { return }
        let mnemonic = try await deeplinks.deriveMnemonic(deeplinkCallbackUrl: callbackURLString)
        try await NymVpnAccountStorage(
            dataDir: try dataFolderURL().path(),
            environment: networkEnv
        ).loginWithDeeplinkMnemonic(deeplinkMnemonic: mnemonic)
        self.deeplinks = nil
        await checkCredentialImport()
        #elseif os(macOS)
        try await grpcManager.storePrivyAccount(callbackURLString)
        await checkCredentialImport()
        #endif
        broadcast(.didReceiveAccountLinkCallback)
    }

    func autologin(kind: NymDeeplinkKind) async throws -> (url: String, pinCode: String)? {
        let locale = Locale.current.language.languageCode?.identifier.lowercased() ?? "en"
        let name = "default"
        #if os(iOS)
        guard let networkEnv = configurationManager.networkEnv() else { return nil }
        let result = try await NymVpnAccountStorage(
            dataDir: try dataFolderURL().path(),
            environment: networkEnv
        ).getAutologinDeeplink(
            params: .init(
                client: .mobile,
                locale: locale,
                kind: kind.deeplinkKind,
                name: name
            )
        )
        return (url: result.url, pinCode: result.pinCode)
        #elseif os(macOS)
        return try await grpcManager.autologin(locale: locale, name: name, deeplinkKind: kind)
        #endif
    }

    func handleSubscriptionPayment() async throws {
        #if os(macOS)
        try await grpcManager.handleSubscriptionPayment()
        broadcast(.didReceiveSubscriptionPayment)
        try? await Task.sleep(for: .seconds(2))
        await updateAccountSummary()
        #endif
    }
}

// MARK: - Private helpers

private extension CredentialsStateManager {
    func broadcast(_ event: CredentialsManagerClient.Event) {
        for continuation in subscribers.values {
            continuation.yield(event)
        }
    }

    func checkCredentialImport() async {
        do {
            let isImported: Bool
            #if os(iOS)
            guard let networkEnv = configurationManager.networkEnv() else { return }
            isImported = try await NymVpnAccountStorage(
                dataDir: try dataFolderURL().path(),
                environment: networkEnv
            ).isAccountMnemonicStored()
            #elseif os(macOS)
            isImported = try await grpcManager.isAccountStored()
            #endif
            updateIsCredentialImported(with: isImported)
        } catch {
            logger.error("Failed to check credential import: \(error.localizedDescription)")
            updateIsCredentialImported(with: false)
        }
        await updateDeviceIdentifier()
        await updateAccountIdentifier()
        await updateAccountSummary()
    }

    func updateIsCredentialImported(with value: Bool) {
        guard isCredentialImported != value else { return }
        $isCredentialImported.withLock { $0 = value }
        broadcast(.isCredentialImportedChanged(value))
        if !value {
            updateAccountSummaryFetchFailed(false)
        }
    }

    /// Single mutator for the `accountSummaryFetchFailed` flag. No-ops on unchanged value
    /// and broadcasts the change to subscribers, keeping stored state and event stream aligned.
    func updateAccountSummaryFetchFailed(_ value: Bool) {
        guard accountSummaryFetchFailed != value else { return }
        accountSummaryFetchFailed = value
        broadcast(.accountSummaryFetchFailedChanged(value))
    }

    func fetchAccountSummary() async {
        #if os(iOS)
        do {
            let dataDir = try dataFolderURL().path()
            let env = try configurationManager.networkEnv() ?? .newWithMainnetFallback()
            guard let summary = try await NymVpnAccountStorage(
                dataDir: dataDir,
                environment: env
            ).getAccountSummary() else {
                logger.debug("fetchAccountSummary (iOS): getAccountSummary returned nil without throwing")
                updateAccountSummaryFetchFailed(true)
                return
            }
            let innerSub = summary.subscription?.subscription
            let newSummary = AccountSummary(
                validUntilTimeInterval: innerSub?.validUntilUtc,
                trafficUsedGb: summary.trafficUsedGb,
                trafficLimitGb: summary.trafficLimitGb,
                trafficResetTimeInterval: summary.trafficResetTime,
                accountAddress: summary.accountAddr,
                cannonicalAccountAddress: summary.canonicalAccountAddr,
                accountAuthMethod: summary.authMethods.map { AccountAuthMethod(vpnAccountMethod: $0) },
                isLinked: summary.isLinked(),
                isActive: summary.isSubscriptionActive(),
                isAutoRenewEnabled: innerSub?.isRecurring ?? false,
                subscription: summary.subscription.map { Subscription(from: $0) }
            )
            accountSummary = newSummary
            broadcast(.accountSummaryChanged(newSummary))
            updateAccountSummaryFetchFailed(false)
        } catch {
            logger.error(
                "fetchAccountSummary (iOS) failed errorType=\(String(describing: Swift.type(of: error)))"
            )
            updateAccountSummaryFetchFailed(true)
        }
        #elseif os(macOS)
        do {
            let summary = try await grpcManager.accountSummary()
            accountSummary = summary
            broadcast(.accountSummaryChanged(summary))
            updateAccountSummaryFetchFailed(false)
        } catch {
            logger.error(
                "fetchAccountSummary (macOS) failed errorType=\(String(describing: Swift.type(of: error)))"
            )
            updateAccountSummaryFetchFailed(true)
        }
        #endif
    }

    func updateDeviceIdentifier() async {
        let newId: String?
        #if os(iOS)
        guard let dataDir = try? dataFolderURL().path(),
              let networkEnv = configurationManager.networkEnv()
        else { return }
        newId = try? await NymVpnAccountStorage(
            dataDir: dataDir,
            environment: networkEnv
        ).getDeviceIdentity()
        #elseif os(macOS)
        newId = try? await grpcManager.deviceIdentifier()
        #endif
        guard deviceIdentifier != newId else { return }
        deviceIdentifier = newId
        broadcast(.deviceIdentifierChanged(newId))
    }

    func updateAccountIdentifier() async {
        let newId: String?
        #if os(iOS)
        guard let dataDir = try? dataFolderURL().path() else { return }
        guard let env = try? configurationManager.networkEnv() ?? .newWithMainnetFallback() else { return }
        newId = try? await NymVpnAccountStorage(
            dataDir: dataDir,
            environment: env
        ).getAccountIdentity()
        #elseif os(macOS)
        newId = try? await grpcManager.accountIdentifier()
        #endif
        guard accountIdentifier != newId else { return }
        accountIdentifier = newId
        broadcast(.accountIdentifierChanged(newId))
    }

    func resetExpiryDismissalsIfNeeded() {
        guard let accountSummary,
              accountSummary.isActive,
              !accountSummary.isExpiringSoon,
              !accountSummary.isExpiringWarning
        else { return }
        $expiryWarningDismissedAt.withLock { $0 = 0 }
        $expirySoonDismissedAt.withLock { $0 = 0 }
    }

    func isAccountSubscriptionDateValid() -> Bool {
        guard let validUntilDate = accountSummary?.validUntilDate,
              validUntilDate > Date()
        else { return false }
        return true
    }

    #if os(macOS)
    func startGRPCManagerObservation() {
        Task { [weak self] in
            guard let self else { return }
            for await event in grpcManager.observe() {
                switch event {
                case .errorReasonChanged(let error):
                    if let errorReason = error as? ErrorReason, errorReason == .noAccountStored {
                        $isCredentialImported.withLock { $0 = false }
                        broadcast(.isCredentialImportedChanged(false))
                    }
                case .isServingChanged(true):
                    await checkCredentialImport()
                default:
                    break
                }
            }
        }
    }
    #endif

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
}
