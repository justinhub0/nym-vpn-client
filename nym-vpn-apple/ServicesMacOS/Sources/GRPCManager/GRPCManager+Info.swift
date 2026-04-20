extension GRPCManager {
    public func version() async throws {
        try await grpcManager.version()
    }

    public func updateErrorReportingIfNeeded(with isEnabled: Bool) async throws {
        try await grpcManager.updateErrorReporting(isEnabled)
    }

    public func updateNetworkStatisticsIfNeeded(with isEnabled: Bool) async throws {
        try await grpcManager.updateNetworkStatistics(isEnabled)
    }

    public func needFullDiskAccess() async throws -> Bool {
        try await grpcManager.needFullDiskAccess()
    }

    public func runDiagnostic() async throws -> String? {
        try await grpcManager.runDiagnostic()
    }
}
