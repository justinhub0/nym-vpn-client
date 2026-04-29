import Dependencies
import Foundation
import FeatureFlagsClient

@MainActor public final class FeatureFlagsManager: ObservableObject {
    @Dependency(\.featureFlagsClient) private var client

    public static let shared = FeatureFlagsManager()
    private init() {}

    public var isMixnetTuningEnabled = false

    private var observationTask: Task<Void, Never>?

    public func setup() {
        Task { await client.setup() }
        observationTask?.cancel()
        observationTask = Task { [weak self] in
            guard let self else { return }
            for await event in client.observe() {
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    switch event {
                    case .isMixnetTuningEnabledChanged(let value):
                        isMixnetTuningEnabled = value
                    }
                }
            }
        }
    }
}
