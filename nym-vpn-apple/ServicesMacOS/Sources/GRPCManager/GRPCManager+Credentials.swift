import ConnectionTypes
import NymVPNRpc

extension GRPCManager {
    public func storeAccount(with request: StoreAccountRequest) async throws {
        try await grpcManager.storeAccount(request)
    }

    public func forgetAccount() async throws {
        try await grpcManager.forgetAccount()
    }

    public func isAccountStored() async throws -> Bool {
        try await grpcManager.isAccountStored()
    }

    public func accountSummary() async throws -> AccountSummary? {
        try await grpcManager.accountSummary()
    }

    public func accountLinks(for locale: String) async throws -> (account: String?, signIn: String?, signUp: String?) {
        try await grpcManager.accountLinks(locale)
    }

    public func privyLogin(locale: String, name: String, kind: NymDeeplinkKind) async throws -> String? {
        try await grpcManager.privyLogin(locale, name, kind)
    }

    public func storePrivyAccount(with callbackURLString: String) async throws {
        try await grpcManager.storePrivyAccount(callbackURLString)
    }

    public func handleSubscriptionPayment() async throws {
        try await grpcManager.handleSubscriptionPayment()
    }

    public func autologin(
        locale: String,
        name: String,
        deeplinkKind: NymDeeplinkKind
    ) async throws -> (url: String, pinCode: String)? {
        try await grpcManager.autologin(locale, name, deeplinkKind)
    }
}
