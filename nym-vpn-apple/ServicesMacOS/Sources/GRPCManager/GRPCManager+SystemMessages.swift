import MessageModels
import NymVPNRpc

extension GRPCManager {
    public func fetchSystemMessages() async throws -> [NymNetworkMessage] {
        try await grpcManager.fetchSystemMessages()
    }

    public func fetchCompatibleVersions() async throws -> (macOS: String?, core: String?) {
        try await grpcManager.fetchCompatibleVersions()
    }

    public func fetchFeatureFlags() async throws -> FeatureFlags? {
        try await grpcManager.fetchFeatureFlags()
    }
}
