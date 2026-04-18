#if os(macOS)
import Combine
import Dependencies
import GRPCManager

extension GRPCManagerClient: DependencyKey {
    public static var liveValue: GRPCManagerClient {
        GRPCManagerClient(
            observe: {
                AsyncStream { continuation in
                    let task = Task { @MainActor in
                        await withTaskGroup(of: Void.self) { group in
                            let grpc = GRPCManager.shared

                            group.addTask { @MainActor in
                                for await value in grpc.$isServing.values {
                                    continuation.yield(.isServingChanged(value))
                                }
                            }
                            group.addTask { @MainActor in
                                for await value in grpc.$tunnelStatus.values {
                                    continuation.yield(.tunnelStatusChanged(value))
                                }
                            }
                            group.addTask { @MainActor in
                                for await value in grpc.$errorReason.values {
                                    continuation.yield(.errorReasonChanged(value))
                                }
                            }
                            group.addTask { @MainActor in
                                for await value in grpc.$connectedDate.values {
                                    continuation.yield(.connectedDateChanged(value))
                                }
                            }
                            group.addTask { @MainActor in
                                for await value in grpc.$connectionRetryAttempt.values {
                                    continuation.yield(.connectionRetryAttemptChanged(value))
                                }
                            }
                            group.addTask { @MainActor in
                                for await value in grpc.$tunnelConnectingState.values {
                                    continuation.yield(.tunnelConnectingStateChanged(value))
                                }
                            }
                            group.addTask { @MainActor in
                                for await value in grpc.$connectionInfoData.values {
                                    continuation.yield(.connectionInfoDataChanged(value))
                                }
                            }
                            group.addTask { @MainActor in
                                for await value in grpc.$networkName.values {
                                    continuation.yield(.networkNameChanged(value))
                                }
                            }
                            group.addTask { @MainActor in
                                for await value in grpc.$daemonVersion.values {
                                    continuation.yield(.daemonVersionChanged(value))
                                }
                            }
                        }
                    }
                    continuation.onTermination = { _ in task.cancel() }
                }
            },
            // Connection
            config: { await GRPCManager.shared.config() },
            updateConfig: { try await GRPCManager.shared.updateConfig(newConfig: $0) },
            connect: { try await GRPCManager.shared.connect() },
            disconnect: { try await GRPCManager.shared.disconnect() },
            setEnableLewes: { try await GRPCManager.shared.setEnableLewes($0) },
            setEnableAdBlocking: { try await GRPCManager.shared.setEnableAdBlocking($0) },
            setDisableIpv6: { try await GRPCManager.shared.setDisableIpv6($0) },
            setAllowLan: { try await GRPCManager.shared.setAllowLan($0) },
            // Credentials
            storeAccount: { try await GRPCManager.shared.storeAccount(with: $0) },
            forgetAccount: { try await GRPCManager.shared.forgetAccount() },
            isAccountStored: { try await GRPCManager.shared.isAccountStored() },
            accountSummary: { try await GRPCManager.shared.accountSummary() },
            accountLinks: { try await GRPCManager.shared.accountLinks(for: $0) },
            privyLogin: { try await GRPCManager.shared.privyLogin(locale: $0, name: $1, kind: $2) },
            storePrivyAccount: { try await GRPCManager.shared.storePrivyAccount(with: $0) },
            handleSubscriptionPayment: { try await GRPCManager.shared.handleSubscriptionPayment() },
            autologin: { try await GRPCManager.shared.autologin(locale: $0, name: $1, deeplinkKind: $2) },
            // Devices
            deviceIdentifier: { try await GRPCManager.shared.deviceIdentifier() },
            accountIdentifier: { try await GRPCManager.shared.accountIdentifier() },
            // DNS
            getDefaultDns: { try await GRPCManager.shared.getDefaultDns() },
            setEnableCustomDns: { try await GRPCManager.shared.setEnableCustomDns(enable: $0) },
            setCustomDns: { try await GRPCManager.shared.setCustomDns(dnsServers: $0) },
            // Environment
            switchEnvironment: { try await GRPCManager.shared.switchEnvironment(to: $0) },
            // Gateways
            gateways: { try await GRPCManager.shared.gateways(for: $0) },
            // Info
            version: { try await GRPCManager.shared.version() },
            updateErrorReporting: { try await GRPCManager.shared.updateErrorReportingIfNeeded(with: $0) },
            updateNetworkStatistics: { try await GRPCManager.shared.updateNetworkStatisticsIfNeeded(with: $0) },
            needFullDiskAccess: { try await GRPCManager.shared.needFullDiskAccess() },
            runDiagnostic: { try await GRPCManager.shared.runDiagnostic() },
            // Logs
            deleteLog: { try await GRPCManager.shared.deleteLog() },
            // Socks5
            socks5Status: { try await GRPCManager.shared.socks5Status() },
            disableSocks5: { try await GRPCManager.shared.disableSocks5() },
            enableSocks5: { try await GRPCManager.shared.enableSocks5(socks5Settings: $0, httpRpcSettings: $1, exitPoint: $2) },
            // System Messages
            fetchSystemMessages: { try await GRPCManager.shared.fetchSystemMessages() },
            fetchCompatibleVersions: { try await GRPCManager.shared.fetchCompatibleVersions() },
            fetchFeatureFlags: { try await GRPCManager.shared.fetchFeatureFlags() }
        )
    }
}
#endif
