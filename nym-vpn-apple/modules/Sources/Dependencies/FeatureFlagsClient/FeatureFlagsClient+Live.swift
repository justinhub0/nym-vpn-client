import AppSettingsCore
import ConfigurationManagerClient
import Dependencies
import Foundation
import Sharing
#if os(iOS)
import NymVPNLib
#endif

// MARK: - DependencyKey

extension FeatureFlagsClient: DependencyKey {
    public static var liveValue: FeatureFlagsClient {
        let manager = FeatureFlagsStateManager.shared
        return FeatureFlagsClient(
            setup: { await MainActor.run { manager.setup() } },
            observe: { manager.makeStream() }
        )
    }
}

// MARK: - FeatureFlagsStateManager

@MainActor private final class FeatureFlagsStateManager {
    static let shared = FeatureFlagsStateManager()

    nonisolated init() {}

    @Dependency(\.configurationManager)
    private var configurationManager
    #if os(macOS)
    @Dependency(\.grpcManager)
    private var grpcManager
    #endif

    @Shared(.isMixnetTuningEnabled)
    private var isMixnetTuningEnabled

    private var subscribers: [UUID: AsyncStream<FeatureFlagsClient.Event>.Continuation] = [:]
    private var periodicTask: Task<Void, Never>?
    private var observationTask: Task<Void, Never>?
    #if os(macOS)
    private var grpcObservationTask: Task<Void, Never>?
    #endif

    func setup() {
        startObservingEnvironment()
        startPeriodicRefresh()
        updateFeatureFlags()
    }

    nonisolated func makeStream() -> AsyncStream<FeatureFlagsClient.Event> {
        AsyncStream { continuation in
            Task { @MainActor in
                let id = UUID()
                self.subscribers[id] = continuation
                continuation.onTermination = { [weak self] _ in
                    Task { @MainActor in self?.subscribers.removeValue(forKey: id) }
                }
            }
        }
    }

    private func broadcast(_ event: FeatureFlagsClient.Event) {
        for continuation in subscribers.values {
            continuation.yield(event)
        }
    }

    private func startObservingEnvironment() {
        observationTask?.cancel()
        observationTask = Task { [weak self] in
            guard let self else { return }
            for await event in configurationManager.observe() {
                #if os(iOS)
                if case .currentEnvChanged = event {
                    await MainActor.run { self.updateFeatureFlags() }
                }
                #elseif os(macOS)
                if case .currentEnvChanged = event {
                    await MainActor.run { self.updateFeatureFlags() }
                }
                #endif
            }
        }
        #if os(macOS)
        grpcObservationTask?.cancel()
        grpcObservationTask = Task { [weak self] in
            guard let self else { return }
            for await event in grpcManager.observe() {
                if case .isServingChanged(let serving) = event, serving {
                    await MainActor.run { self.updateFeatureFlags() }
                }
            }
        }
        #endif
    }

    private func startPeriodicRefresh() {
        periodicTask?.cancel()
        periodicTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(600))
                guard !Task.isCancelled else { break }
                await MainActor.run { self?.updateFeatureFlags() }
            }
        }
    }

    private func updateFeatureFlags() {
        Task { [weak self] in
            guard let self else { return }
            #if os(iOS)
            guard let flags = configurationManager.networkEnv()?.current().featureFlags else { return }
            let newValue = flags.isMixnetTuningEnabled() ?? isMixnetTuningEnabled
            #elseif os(macOS)
            guard let flags = try? await grpcManager.fetchFeatureFlags() else { return }
            let newValue = flags.isMixnetTuningEnabled() ?? isMixnetTuningEnabled
            #endif
            await MainActor.run { [weak self] in
                guard let self else { return }
                $isMixnetTuningEnabled.withLock { $0 = newValue }
                broadcast(.isMixnetTuningEnabledChanged(newValue))
            }
        }
    }
}
