import Combine
import ConnectionTypes
import CredentialsManagerClient
import Dependencies
import Foundation
#if os(iOS)
import ErrorHandler
import NymVPNLib
#endif

@MainActor public final class CredentialsManager: ObservableObject {
    @Dependency(\.credentialsManager) private var client

    public static let shared = CredentialsManager()

    public var deviceIdentifier: String? { client.deviceIdentifier() }
    @Published public var accountIdentifier: String?
    @Published public var didReceiveAccountLinkCallback = false
    @Published public var didReceiveSubscriptionPayment = false
    /// True when the last `fetchAccountSummary` attempt failed (use for UI signal).
    @Published public private(set) var accountSummaryLastFetchFailed = false

    @Published public var accountSummary: AccountSummary?

    public var isValidCredentialImported: Bool { client.isValidCredentialImported() }
    public var accountToken: String? { client.accountToken() }

    private var eventsTask: Task<Void, Never>?
    private var didSetup = false

    private init() {}

    public func setup() {
        guard !didSetup else { return }
        didSetup = true
        eventsTask = Task { [weak self] in
            guard let self else { return }
            for await event in client.observe() {
                guard !Task.isCancelled else { break }
                switch event {
                case .isCredentialImportedChanged:
                    break
                case .accountSummaryChanged(let summary):
                    accountSummary = summary
                case .accountSummaryFetchFailedChanged(let failed):
                    accountSummaryLastFetchFailed = failed
                case .accountIdentifierChanged(let id):
                    accountIdentifier = id
                case .deviceIdentifierChanged:
                    break
                case .didReceiveAccountLinkCallback:
                    didReceiveAccountLinkCallback = true
                case .didReceiveSubscriptionPayment:
                    didReceiveSubscriptionPayment = true
                }
            }
        }
        // Seed initial state from current values before setup runs
        accountSummary = client.accountSummary()
        accountIdentifier = client.accountIdentifier()
        Task { await client.setup() }
    }

    public func add(credential: String) async throws {
        do {
            try await client.addCredential(credential)
        } catch {
#if os(iOS)
            if let vpnError = error as? VpnError {
                throw VPNErrorReason(with: vpnError)
            }
#endif
            throw error
        }
    }

    public func createMnemonic() async throws {
        try await client.createMnemonic()
    }

    public func mnemonic() async throws -> String {
        try await client.mnemonic()
    }

    public func registerAccount() async throws {
        try await client.registerAccount()
    }

    public func removeCredential() async throws {
        try await client.removeCredential()
    }

    public func privyLogin(kind: NymDeeplinkKind) async throws -> String? {
        didReceiveAccountLinkCallback = false
        return try await client.privyLogin(kind: kind)
    }

    public func storeDeeplink(callbackURLString: String) async throws {
        try await client.storeDeeplink(callbackURLString)
    }

    public func handleSubscriptionPayment() async throws {
        try await client.handleSubscriptionPayment()
    }

    public func autologin(kind: NymDeeplinkKind) async throws -> (url: String, pinCode: String)? {
        try await client.autologin(kind: kind)
    }

    public func isAccountValid() async -> Bool {
        await client.isAccountValid()
    }

    public func isAccountActive() -> Bool {
        client.isAccountActive()
    }

    public func updateAccountSummary() async {
        await client.updateAccountSummary()
    }

    public func waitUntilActive() async {
        await client.waitUntilActive()
    }
}
