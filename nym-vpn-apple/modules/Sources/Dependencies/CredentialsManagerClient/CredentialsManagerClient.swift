import ConnectionTypes
import Dependencies
import DependenciesMacros
import Foundation

// MARK: - CredentialsClientError

public enum CredentialsClientError: Error {
    case daemonNotConnected
}

// MARK: - CredentialsManagerClient

@DependencyClient
public struct CredentialsManagerClient: Sendable {
    // MARK: - Observation
    public var observe: @Sendable () -> AsyncStream<Event> = { .never }

    // MARK: - Lifecycle
    public var setup: @Sendable () async -> Void

    // MARK: - Credential management
    public var addCredential: @Sendable (_ credential: String) async throws -> Void
    public var createMnemonic: @Sendable () async throws -> Void
    public var mnemonic: @Sendable () async throws -> String
    public var registerAccount: @Sendable () async throws -> Void
    public var removeCredential: @Sendable () async throws -> Void

    // MARK: - Account
    public var isAccountValid: @Sendable () async -> Bool = { false }
    public var isAccountActive: @MainActor @Sendable () -> Bool = { false }
    public var updateAccountSummary: @Sendable () async -> Void = {}
    public var waitUntilActive: @Sendable () async -> Void = {}
    public var privyLogin: @Sendable (_ kind: NymDeeplinkKind) async throws -> String? = { _ in nil }
    public var storeDeeplink: @Sendable (_ callbackURLString: String) async throws -> Void
    public var autologin: @Sendable (_ kind: NymDeeplinkKind) async throws
        -> (url: String, pinCode: String)? = { _ in nil }
    public var handleSubscriptionPayment: @Sendable () async throws -> Void = {}

    // MARK: - State accessors
    public var isValidCredentialImported: @MainActor @Sendable () -> Bool = { false }
    public var accountToken: @MainActor @Sendable () -> String? = { nil }
    public var accountSummary: @MainActor @Sendable () -> AccountSummary? = { nil }
    public var accountSummaryFetchFailed: @MainActor @Sendable () -> Bool = { false }
    public var accountIdentifier: @MainActor @Sendable () -> String? = { nil }
    public var deviceIdentifier: @MainActor @Sendable () -> String? = { nil }
}

// MARK: - Event

extension CredentialsManagerClient {
    public enum Event: Sendable {
        case isCredentialImportedChanged(Bool)
        case accountSummaryChanged(AccountSummary?)
        case accountSummaryFetchFailedChanged(Bool)
        case accountIdentifierChanged(String?)
        case deviceIdentifierChanged(String?)
        case didReceiveAccountLinkCallback
        case didReceiveSubscriptionPayment
    }
}

// MARK: - TestDependencyKey

extension CredentialsManagerClient: TestDependencyKey {
    public static var testValue: CredentialsManagerClient { CredentialsManagerClient() }
}

// MARK: - DependencyValues

extension DependencyValues {
    public var credentialsManager: CredentialsManagerClient {
        get { self[CredentialsManagerClient.self] }
        set { self[CredentialsManagerClient.self] = newValue }
    }
}
