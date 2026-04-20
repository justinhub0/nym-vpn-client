import NymVPNRpc

extension GRPCManager {
    public func getDefaultDns() async throws -> [IpAddr] {
        try await grpcManager.getDefaultDns()
    }

    public func setEnableCustomDns(enable: Bool) async throws {
        try await grpcManager.setEnableCustomDns(enable)
    }

    public func setCustomDns(dnsServers: [IpAddr]) async throws {
        try await grpcManager.setCustomDns(dnsServers)
    }
}
