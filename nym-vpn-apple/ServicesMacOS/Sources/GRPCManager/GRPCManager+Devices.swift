extension GRPCManager {
    public func deviceIdentifier() async throws -> String? {
        try await grpcManager.deviceIdentifier()
    }

    public func accountIdentifier() async throws -> String? {
        try await grpcManager.accountIdentifier()
    }
}
