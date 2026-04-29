import ConnectionManagerClient
import Dependencies
import Foundation
import UserNotifications
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - DependencyKey

extension NotificationsClient: DependencyKey {
    public static var liveValue: NotificationsClient {
        let manager = NotificationsStateManager.shared
        return NotificationsClient(
            setup: { await MainActor.run { manager.setup() } },
            observe: { manager.makeStream() }
        )
    }
}

// MARK: - NotificationsStateManager

@MainActor private final class NotificationsStateManager: NSObject {
    static let shared = NotificationsStateManager()
    private nonisolated override init() { super.init() }

    @Dependency(\.connectionManager)
    private var connectionManager

    private let userNotificationCenter = UNUserNotificationCenter.current()
    private var subscribers: [UUID: AsyncStream<NotificationsClient.Event>.Continuation] = [:]
    private var observationTask: Task<Void, Never>?

    func setup() {
        userNotificationCenter.delegate = self
        checkNotificationPermission()
        startObservingTunnelStatus()
    }

    nonisolated func makeStream() -> AsyncStream<NotificationsClient.Event> {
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

    private func broadcast(_ event: NotificationsClient.Event) {
        for continuation in subscribers.values {
            continuation.yield(event)
        }
    }

    private func checkNotificationPermission() {
        Task { [weak self] in
            guard let self else { return }
            let settings = await userNotificationCenter.notificationSettings()
            let granted: Bool
            switch settings.authorizationStatus {
            case .authorized, .provisional:
                granted = true
            default:
                granted = false
            }
            await MainActor.run { self.broadcast(.permissionGrantedChanged(granted)) }
        }
    }

    private func requestNotificationPermission() {
        #if os(iOS)
        let options: UNAuthorizationOptions = [.alert, .badge, .sound]
        #elseif os(macOS)
        let options: UNAuthorizationOptions = [.alert, .badge, .sound, .provisional]
        #endif
        userNotificationCenter.requestAuthorization(options: options) { [weak self] granted, _ in
            Task { @MainActor [weak self] in
                self?.broadcast(.permissionGrantedChanged(granted))
            }
        }
    }

    private func startObservingTunnelStatus() {
        observationTask?.cancel()
        observationTask = Task { [weak self] in
            guard let self else { return }
            for await event in connectionManager.observe() {
                if case .tunnelStatusChanged(let status) = event, status == .connected {
                    await askForPermissionIfNeeded()
                }
            }
        }
    }

    private func askForPermissionIfNeeded() async {
        let status = await userNotificationCenter.notificationSettings().authorizationStatus
        guard status == .notDetermined else { return }
        requestNotificationPermission()
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension NotificationsStateManager: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {}

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        let isAppActive: Bool = await MainActor.run {
            #if os(iOS)
            UIApplication.shared.applicationState == .active
            #elseif os(macOS)
            NSApplication.shared.isActive
            #endif
        }
        return isAppActive ? [] : [.badge, .banner, .sound]
    }
}
