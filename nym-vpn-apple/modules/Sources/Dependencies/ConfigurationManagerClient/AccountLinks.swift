public struct AccountLinks: Sendable {
    public let account: String?
    public let signIn: String
    public let signUp: String

    public init(account: String?, signIn: String, signUp: String) {
        self.account = account
        self.signIn = signIn
        self.signUp = signUp
    }
}
