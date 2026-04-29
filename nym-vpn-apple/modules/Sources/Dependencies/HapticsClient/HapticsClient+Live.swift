import AppSettingsCore
import Dependencies
#if os(iOS)
import UIKit
#endif

// MARK: - DependencyKey

extension HapticsClient: DependencyKey {
    public static var liveValue: HapticsClient {
        #if os(iOS)
        let medium = UIImpactFeedbackGenerator(style: .medium)
        let soft = UIImpactFeedbackGenerator(style: .soft)
        let notification = UINotificationFeedbackGenerator()
        medium.prepare()
        soft.prepare()
        notification.prepare()
        return HapticsClient(
            softImpact: { soft.impactOccurred() },
            impact: { medium.impactOccurred() },
            success: { notification.notificationOccurred(.success) },
            error: { notification.notificationOccurred(.error) },
            warning: { notification.notificationOccurred(.warning) }
        )
        #else
        return HapticsClient()
        #endif
    }
}
