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
@Observable @MainActor
public final class AppSettings {
    public static let shared = AppSettings()

    // MARK: - Appearance

    @ObservationIgnored @Shared(.currentAppearance) public var currentAppearance

#if os(macOS)
    @ObservationIgnored @Shared(.appMode) public var appMode
#endif

    // MARK: - Account

    @ObservationIgnored @Shared(.isCredentialImported) public var isCredentialImported
    @ObservationIgnored @Shared(.accountToken) public var accountToken
    @ObservationIgnored @Shared(.isPassphraseStored) public var isPassphraseStored

    // MARK: - Onboarding

    @ObservationIgnored @Shared(.welcomeScreenDidDisplay) public var welcomeScreenDidDisplay
    @ObservationIgnored @Shared(.onboardingDidDisplay) public var onboardingDidDisplay
    @ObservationIgnored @Shared(.isSmallScreen) public var isSmallScreen

    // MARK: - Connection

    @ObservationIgnored @Shared(.connectionConfig) public var connectionConfig
    @ObservationIgnored @Shared(.countryStore) public var countryStore
    @ObservationIgnored @Shared(.gatewayStore) public var gatewayStore
    @ObservationIgnored @Shared(.shouldReconnect) public var shouldReconnect

    // MARK: - Environment

    /// Stored in the app group container. Readable by the network extension.
    @ObservationIgnored @Shared(.currentEnv) public var currentEnv

    // MARK: - Privacy & Diagnostics

    @ObservationIgnored @Shared(.isErrorReportingOn) public var isErrorReportingOn
    /// Stored in the app group container. Readable by the network extension.
    @ObservationIgnored @Shared(.isDebugLogsOn) public var isDebugLogsOn

    // MARK: - VPN Features

    @ObservationIgnored @Shared(.isIPv6TrafficEnabled) public var isIPv6TrafficEnabled
    @ObservationIgnored @Shared(.isLanBypassEnabled) public var isLanBypassEnabled
    @ObservationIgnored @Shared(.isAdBlockerEnabled) public var isAdBlockerEnabled
    @ObservationIgnored @Shared(.isLewesEnabled) public var isLewesEnabled
    @ObservationIgnored @Shared(.isQuicEnabled) public var isQuicEnabled
    @ObservationIgnored @Shared(.isMixnetTuningEnabled) public var isMixnetTuningEnabled

    // MARK: - Custom DNS

    @ObservationIgnored @Shared(.isCustomDnsEnabled) public var isCustomDnsEnabled
    @ObservationIgnored @Shared(.customDns) public var customDns: [String]

    // MARK: - Statistics

    @ObservationIgnored @Shared(.isStatisticsEnabled) public var isStatisticsEnabled
    @ObservationIgnored @Shared(.statisticsConnectionCount) public var statisticsConnectionCount

    // MARK: - Subscription / Expiry

    @ObservationIgnored @Shared(.expiryWarningDismissedAt) public var expiryWarningDismissedAt
    @ObservationIgnored @Shared(.expirySoonDismissedAt) public var expirySoonDismissedAt

    // MARK: - Lifecycle

    public func resetUserDefaults() {
        let defaults = UserDefaults.standard
        defaults.dictionaryRepresentation().keys.forEach { defaults.removeObject(forKey: $0) }
    }
}
