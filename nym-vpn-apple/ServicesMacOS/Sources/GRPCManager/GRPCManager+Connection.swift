import ConnectionTypes

extension GRPCManager {
    public func config() async -> ConnectionConfig? {
        await grpcManager.config()
    }

    public func updateConfig(newConfig: ConnectionConfig) async throws {
        try await grpcManager.updateConfig(newConfig)
    }

    public func connect() async throws {
        try await grpcManager.connect()
    }

    public func disconnect() async throws {
        try await grpcManager.disconnect()
    }

    public func setEnableLewes(_ enabled: Bool) async throws {
        try await grpcManager.setEnableLewes(enabled)
    }

    public func setEnableAdBlocking(_ enabled: Bool) async throws {
        try await grpcManager.setEnableAdBlocking(enabled)
    }

    public func setDisableIpv6(_ disabled: Bool) async throws {
        try await grpcManager.setDisableIpv6(disabled)
    }

    public func setAllowLan(_ allowed: Bool) async throws {
        try await grpcManager.setAllowLan(allowed)
    }
}
