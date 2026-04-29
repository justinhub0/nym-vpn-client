import Dependencies
import Foundation
import NotificationsClient

@MainActor public final class NotificationsManager: NSObject, ObservableObject {
    @Dependency(\.notificationsManager) private var client

    public static let shared = NotificationsManager()
    private override init() { super.init() }

    @Published public var permissionGranted = false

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
                    case .permissionGrantedChanged(let value):
                        permissionGranted = value
                    }
                }
            }
        }
    }
}
