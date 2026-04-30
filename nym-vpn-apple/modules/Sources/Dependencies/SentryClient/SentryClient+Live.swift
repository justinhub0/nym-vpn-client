import AppSettingsCore
import Dependencies
import Sharing
#if os(iOS)
import Sentry
#endif

// MARK: - DependencyKey

extension SentryClient: DependencyKey {
    public static var liveValue: SentryClient {
        #if os(iOS)
        SentryClient(
            setup: { await MainActor.run { SentryStateManager.shared.setup() } }
        )
        #else
        SentryClient(setup: {})
        #endif
    }
}

// MARK: - SentryStateManager (iOS)

#if os(iOS)
@MainActor private final class SentryStateManager {
    static let shared = SentryStateManager()

    @Shared(.isErrorReportingOn)
    private var isErrorReportingOn

    private var observationTask: Task<Void, Never>?

    private init() {}

    func setup() {
        configureSentry()
        startObserving()
    }

    private func startObserving() {
        observationTask?.cancel()
        observationTask = Task { [weak self] in
            guard let self else { return }
            var lastValue = isErrorReportingOn
            for await newValue in $isErrorReportingOn.publisher.values {
                defer { lastValue = newValue }
                guard newValue != lastValue else { continue }
                await MainActor.run { self.configureSentry() }
            }
        }
    }

    private func configureSentry() {
        if isErrorReportingOn {
            SentrySDK.start { options in
                options.dsn = "https://f860c307259ffe7827fa4ecdfaa8834f@o967446.ingest.us.sentry.io/4507135758237696"
                options.debug = false
                options.tracesSampleRate = 1.0
            }
        } else {
            SentrySDK.close()
        }
    }
}
#endif
