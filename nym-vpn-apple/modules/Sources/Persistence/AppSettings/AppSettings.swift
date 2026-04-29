import Sharing
import Foundation
import Observation

/// The canonical, Point-Free Way implementation of app-wide persisted settings.
///
/// Each property is backed by a `@Shared` value that reads from and writes to
/// `UserDefaults` automatically. Any number of callers declaring `@Shared(.sameKey)`
/// stay in sync without any manual notification or Combine piping.
///
/// **Appearance side effects** (`NSApp.appearance`, `overrideUserInterfaceStyle`) are
/// intentionally omitted here. Move them to `.onChange(of: appSettings.currentAppearance)`
/// at the app root or a dedicated `AppearanceModel`.
///
/// **Incremental migration:** The old `Services.AppSettings` shim continues to compile
/// and serve existing callers. Migrate callers one at a time by replacing:
/// - `AppSettings.shared.isX` with `@Shared(.isX) var isX` at the point of use, or
/// - wrapping in `@ObservationIgnored @Shared(.isX) var isX` inside an `@Observable` model.
@Observable
@MainActor public final class AppSettings {
    public static let shared = AppSettings()

    // MARK: - Appearance

    @Shared(.currentAppearance)
    @ObservationIgnored public var currentAppearance

#if os(macOS)
    @Shared(.appMode)
    @ObservationIgnored public var appMode
#endif

    // MARK: - Account

    @Shared(.isCredentialImported)
    @ObservationIgnored public var isCredentialImported
    @Shared(.accountToken)
    @ObservationIgnored public var accountToken
    @Shared(.isPassphraseStored)
    @ObservationIgnored public var isPassphraseStored

    // MARK: - Onboarding

    @Shared(.welcomeScreenDidDisplay)
    @ObservationIgnored public var welcomeScreenDidDisplay
    @Shared(.onboardingDidDisplay)
    @ObservationIgnored public var onboardingDidDisplay
    @Shared(.isSmallScreen)
    @ObservationIgnored public var isSmallScreen

    // MARK: - Connection

    @Shared(.connectionConfig)
    @ObservationIgnored public var connectionConfig
    @Shared(.countryStore)
    @ObservationIgnored public var countryStore
    @Shared(.gatewayStore)
    @ObservationIgnored public var gatewayStore
    @Shared(.shouldReconnect)
    @ObservationIgnored public var shouldReconnect

    // MARK: - Environment

    /// Stored in the app group container. Readable by the network extension.
    @Shared(.currentEnv)
    @ObservationIgnored public var currentEnv

    // MARK: - Privacy & Diagnostics

    @Shared(.isErrorReportingOn)
    @ObservationIgnored public var isErrorReportingOn
    /// Stored in the app group container. Readable by the network extension.
    @Shared(.isDebugLogsOn)
    @ObservationIgnored public var isDebugLogsOn

    // MARK: - VPN Features

    @Shared(.isIPv6TrafficEnabled)
    @ObservationIgnored public var isIPv6TrafficEnabled
    @Shared(.isLanBypassEnabled)
    @ObservationIgnored public var isLanBypassEnabled
    @Shared(.isAdBlockerEnabled)
    @ObservationIgnored public var isAdBlockerEnabled
    @Shared(.isLewesEnabled)
    @ObservationIgnored public var isLewesEnabled
    @Shared(.isQuicEnabled)
    @ObservationIgnored public var isQuicEnabled
    @Shared(.isMixnetTuningEnabled)
    @ObservationIgnored public var isMixnetTuningEnabled

    // MARK: - Custom DNS

    @Shared(.isCustomDnsEnabled)
    @ObservationIgnored public var isCustomDnsEnabled
    @Shared(.customDns)
    @ObservationIgnored public var customDns: [String]

    // MARK: - Statistics

    @Shared(.isStatisticsEnabled)
    @ObservationIgnored public var isStatisticsEnabled
    @Shared(.statisticsConnectionCount)
    @ObservationIgnored public var statisticsConnectionCount

    // MARK: - Subscription / Expiry

    @Shared(.expiryWarningDismissedAt)
    @ObservationIgnored public var expiryWarningDismissedAt
    @Shared(.expirySoonDismissedAt)
    @ObservationIgnored public var expirySoonDismissedAt

    // MARK: - Lifecycle

    public func resetUserDefaults() {
        let defaults = UserDefaults.standard
        defaults.dictionaryRepresentation().keys.forEach { defaults.removeObject(forKey: $0) }
    }
}
