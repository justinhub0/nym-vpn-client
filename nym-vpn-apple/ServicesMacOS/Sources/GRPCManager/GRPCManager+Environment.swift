extension GRPCManager {
    public func switchEnvironment(to environment: String) async throws {
        try await grpcManager.switchEnvironment(environment)
    }
}
