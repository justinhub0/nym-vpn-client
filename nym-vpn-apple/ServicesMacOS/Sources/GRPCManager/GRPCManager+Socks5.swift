import NymVPNRpc

extension GRPCManager {
    public func socks5Status() async throws -> Socks5Status? {
        try await grpcManager.socks5Status()
    }

    public func disableSocks5() async throws {
        try await grpcManager.disableSocks5()
    }

    public func enableSocks5(
        socks5Settings: Socks5Settings,
        httpRpcSettings: HttpRpcSettings,
        exitPoint: ExitPoint
    ) async throws {
        try await grpcManager.enableSocks5(socks5Settings, httpRpcSettings, exitPoint)
    }
}
