import Constants
import Foundation
import Sharing

// MARK: - Key Names

public enum AppSettingKey: String {
    case currentAppearance
    case appMode
    case errorReporting
    case credenitalExists
    case smallScreen
    case welcomeScreenDidDisplay
    case onboardingDidDisplay
    case lastConnectionIntent
    case currentEnv
    case countryStore
    case gatewayStore
    case accountToken
    case ipv6TrafficIsEnabled
    case statistics
    case statisticsConnectionCount
    case quic
    case lanBypass
    case shouldReconnect
    case passphraseStored
    case connectionConfig
    case customDnsIsEnabled
    case customDns
    case isLewesEnabled
    case isMixnetTuningEnabled
    case isAdBlockerEnabled
    case isDebugLogsOn
    case expiryWarningDismissedAt
    case expiryWarningSoonDismissedAt
}

// MARK: - Bool Keys

extension SharedKey where Self == AppStorageKey<Bool>.Default {
    public static var isErrorReportingOn: Self {
        Self[.appStorage(AppSettingKey.errorReporting.rawValue), default: false]
    }
    public static var isCredentialImported: Self {
        Self[.appStorage(AppSettingKey.credenitalExists.rawValue), default: false]
    }
    public static var isSmallScreen: Self {
        Self[.appStorage(AppSettingKey.smallScreen.rawValue), default: false]
    }
    public static var welcomeScreenDidDisplay: Self {
        Self[.appStorage(AppSettingKey.welcomeScreenDidDisplay.rawValue), default: false]
    }
    public static var onboardingDidDisplay: Self {
        Self[.appStorage(AppSettingKey.onboardingDidDisplay.rawValue), default: false]
    }
    public static var isPassphraseStored: Self {
        Self[.appStorage(AppSettingKey.passphraseStored.rawValue), default: false]
    }
    public static var isIPv6TrafficEnabled: Self {
        Self[.appStorage(AppSettingKey.ipv6TrafficIsEnabled.rawValue), default: true]
    }
    public static var isLanBypassEnabled: Self {
        Self[.appStorage(AppSettingKey.lanBypass.rawValue), default: false]
    }
    public static var isAdBlockerEnabled: Self {
        Self[.appStorage(AppSettingKey.isAdBlockerEnabled.rawValue), default: false]
    }
    public static var isLewesEnabled: Self {
        Self[.appStorage(AppSettingKey.isLewesEnabled.rawValue), default: false]
    }
    public static var isStatisticsEnabled: Self {
        Self[.appStorage(AppSettingKey.statistics.rawValue), default: true]
    }
    public static var isQuicEnabled: Self {
        Self[.appStorage(AppSettingKey.quic.rawValue), default: false]
    }
    public static var shouldReconnect: Self {
        Self[.appStorage(AppSettingKey.shouldReconnect.rawValue), default: false]
    }
    public static var isCustomDnsEnabled: Self {
        Self[.appStorage(AppSettingKey.customDnsIsEnabled.rawValue), default: false]
    }
    public static var isMixnetTuningEnabled: Self {
        Self[.appStorage(AppSettingKey.isMixnetTuningEnabled.rawValue), default: false]
    }
    /// Stored in the app group container so the network extension can read it.
    public static var isDebugLogsOn: Self {
        Self[
            .appStorage(
                AppSettingKey.isDebugLogsOn.rawValue,
                store: UserDefaults(suiteName: Constants.groupID.rawValue)
            ),
            default: false
        ]
    }
}

// MARK: - Int Keys

extension SharedKey where Self == AppStorageKey<Int>.Default {
    public static var statisticsConnectionCount: Self {
        Self[.appStorage(AppSettingKey.statisticsConnectionCount.rawValue), default: 0]
    }
}

// MARK: - Double Keys

extension SharedKey where Self == AppStorageKey<Double>.Default {
    public static var expiryWarningDismissedAt: Self {
        Self[.appStorage(AppSettingKey.expiryWarningDismissedAt.rawValue), default: 0]
    }
    public static var expirySoonDismissedAt: Self {
        Self[.appStorage(AppSettingKey.expiryWarningSoonDismissedAt.rawValue), default: 0]
    }
}

// MARK: - String Keys

extension SharedKey where Self == AppStorageKey<String>.Default {
    /// Stored in the app group container so the network extension can read it.
    public static var currentEnv: Self {
        Self[
            .appStorage(
                AppSettingKey.currentEnv.rawValue,
                store: UserDefaults(suiteName: Constants.groupID.rawValue)
            ),
            default: "mainnet"
        ]
    }
}

// MARK: - Optional String Keys

extension SharedKey where Self == AppStorageKey<String?> {
    public static var connectionConfig: Self {
        .appStorage(AppSettingKey.connectionConfig.rawValue)
    }
    public static var countryStore: Self {
        .appStorage(AppSettingKey.countryStore.rawValue)
    }
    public static var gatewayStore: Self {
        .appStorage(AppSettingKey.gatewayStore.rawValue)
    }
    public static var accountToken: Self {
        .appStorage(AppSettingKey.accountToken.rawValue)
    }
}

// MARK: - Migrating DNS Array Key

/// A custom ``SharedKey`` for the `customDns` setting that transparently migrates
/// data from the legacy JSON-string format used by `Services.AppSettings` to the
/// native `[String]` plist-array format used by the Sharing library.
///
/// The migration runs exactly once: the first time the value is loaded, it detects
/// the old JSON string, decodes it, and writes the native array back to UserDefaults.
/// All subsequent loads and saves use the native format.
public struct MigratingDNSArrayKey: SharedKey {
    public typealias Value = [String]
    public typealias Default = _SharedKeyDefault<MigratingDNSArrayKey>

    let key: String
    nonisolated(unsafe) let store: UserDefaults

    public var id: ID { ID(key: key, store: store) }

    public struct ID: Hashable {
        let key: String
        nonisolated(unsafe) let store: UserDefaults
    }

    public func load(
        context: LoadContext<[String]>,
        continuation: LoadContinuation<[String]>
    ) {
        // Fast path: value already stored as a native [String] plist array.
        if let array = store.array(forKey: key) as? [String] {
            continuation.resume(returning: array)
            return
        }
        // Legacy path: value was stored as a JSON-encoded string by Services.AppSettings.
        // Decode and re-save in the native format so this branch only runs once per device.
        if let jsonString = store.string(forKey: key),
           let data = jsonString.data(using: .utf8),
           let entries = try? JSONDecoder().decode([String].self, from: data) {
            store.set(entries, forKey: key)
            continuation.resume(returning: entries)
            return
        }
        continuation.resumeReturningInitialValue()
    }

    public func subscribe(
        context: LoadContext<[String]>,
        subscriber: SharedSubscriber<[String]>
    ) -> SharedSubscription {
        let observer = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: store,
            queue: nil
        ) { [key, store] _ in
            if let array = store.array(forKey: key) as? [String] {
                subscriber.yield(array)
            } else {
                subscriber.yieldReturningInitialValue()
            }
        }
        return SharedSubscription { NotificationCenter.default.removeObserver(observer) }
    }

    public func save(
        _ value: [String],
        context: SaveContext,
        continuation: SaveContinuation
    ) {
        store.set(value, forKey: key)
        continuation.resume()
    }
}

// MARK: - [String] Keys

extension SharedKey where Self == MigratingDNSArrayKey.Default {
    public static var customDns: Self {
        Self[
            MigratingDNSArrayKey(key: AppSettingKey.customDns.rawValue, store: .standard),
            default: []
        ]
    }
}

// MARK: - Enum Keys

extension SharedKey where Self == AppStorageKey<AppSetting.Appearance>.Default {
    public static var currentAppearance: Self {
        Self[.appStorage(AppSettingKey.currentAppearance.rawValue), default: .automatic]
    }
}

#if os(macOS)
extension SharedKey where Self == AppStorageKey<AppSetting.AppMode>.Default {
    public static var appMode: Self {
        Self[.appStorage(AppSettingKey.appMode.rawValue), default: .both]
    }
}
#endif
