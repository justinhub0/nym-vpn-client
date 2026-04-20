import ConnectionTypes

extension GRPCManager {
    public func gateways(for type: NodeType) async throws -> [GatewayNode] {
        try await grpcManager.gateways(type)
    }
}
