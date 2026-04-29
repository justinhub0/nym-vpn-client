import AppSettingsCore
import Components
import ConfigurationManagerClient
import Dependencies
import Foundation
import Logging
import MessageModels
import Sharing
#if os(iOS)
import NymVPNLib
#endif
#if os(macOS)
import GRPCManagerClient
#endif

// MARK: - DependencyKey

extension MessagesManagerClient: DependencyKey {
    public static var liveValue: MessagesManagerClient {
        let manager = MessagesStateManager.shared
        return MessagesManagerClient(
            setup: { await MainActor.run { manager.setup() } },
            observe: { manager.makeStream() },
            processMessages: { MainActor.assumeIsolated { manager.processMessages() } },
            messageDidClose: { MainActor.assumeIsolated { manager.messageDidClose() } },
            addAndProcess: { message in MainActor.assumeIsolated { manager.addAndProcess(message) } },
            hasMessages: { priority in MainActor.assumeIsolated { manager.hasMessages(withPriority: priority) } },
            removeMessages: { priority in MainActor.assumeIsolated { manager.removeMessages(withPriority: priority) } },
            configurePassphraseBanner: { @Sendable ctaAction in
                MainActor.assumeIsolated { manager.configurePassphraseBanner(ctaAction: ctaAction) }
            },
            enqueueExpiryBanner: { @Sendable subtitle, ctaAction, closeAction in
                MainActor.assumeIsolated {
                    manager.enqueueExpiryBanner(
                        subtitle: subtitle,
                        ctaAction: ctaAction,
                        closeAction: closeAction
                    )
                }
            }
        )
    }
}

// MARK: - MessagesStateManager

@MainActor private final class MessagesStateManager {
    static let shared = MessagesStateManager()

    nonisolated init() {}

    @Dependency(\.configurationManager)
    private var configurationManager
    #if os(macOS)
    @Dependency(\.grpcManager)
    private var grpcManager
    #endif
    @Shared(.isPassphraseStored)
    private var isPassphraseStored

    private let logger = Logger(label: "MessagesStateManager")

    private var messages: [SnackBarMessage] = []
    private var timer: Timer?
    private var subscribers: [UUID: AsyncStream<MessagesManagerClient.Event>.Continuation] = [:]
    private var passphraseObservationTask: Task<Void, Never>?

    func setup() {
        fetchSystemMessages()
    }

    nonisolated func makeStream() -> AsyncStream<MessagesManagerClient.Event> {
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

    private func broadcast(_ event: MessagesManagerClient.Event) {
        for continuation in subscribers.values {
            continuation.yield(event)
        }
    }

    func processMessages() {
        timer?.invalidate()

        guard !messages.isEmpty,
              let message = messages.first,
              !message.text.isEmpty
        else {
            broadcast(.currentMessageChanged(nil))
            return
        }

        broadcast(.currentMessageChanged(message))

        guard message.priority != .low else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 20, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.broadcast(.currentMessageChanged(nil)) }
        }
    }

    func messageDidClose() {
        timer?.invalidate()
        guard !messages.isEmpty else { return }
        let removed = messages.removeFirst()
        removed.closeAction?()
        broadcast(.currentMessageChanged(nil))

        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(0.5))
            self?.processMessages()
        }
    }

    func addAndProcess(_ message: SnackBarMessage) {
        let insertIndex = messages.firstIndex { $0.priority < message.priority } ?? messages.endIndex
        messages.insert(message, at: insertIndex)
        processMessages()
    }

    func hasMessages(withPriority priority: BannerPriority) -> Bool {
        messages.contains { $0.priority == priority }
    }

    func removeMessages(withPriority priority: BannerPriority) {
        messages.removeAll { $0.priority == priority }
        broadcast(.currentMessageChanged(nil))
        processMessages()
    }

    func configurePassphraseBanner(ctaAction: @escaping @Sendable () -> Void) {
        passphraseObservationTask?.cancel()
        passphraseObservationTask = Task { [weak self] in
            guard let self else { return }
            for await isStored in $isPassphraseStored.publisher.values {
                await MainActor.run {
                    if isStored {
                        self.removeMessages(withPriority: .low)
                    } else {
                        self.enqueuePassphraseBannerIfNeeded(ctaAction: ctaAction)
                    }
                }
            }
        }
    }

    func enqueueExpiryBanner(
        subtitle: String,
        ctaAction: @escaping @Sendable () -> Void,
        closeAction: @escaping @Sendable () -> Void
    ) {
        guard !hasMessages(withPriority: .high) else { return }

        addAndProcess(
            SnackBarMessage(
                text: "\("planExpiresOn".localizedString):",
                style: .expiry,
                subtitle: subtitle,
                ctaText: "settings.account.renewNow.line1".localizedString
                    + "\n"
                    + "settings.account.renewNow.line2".localizedString,
                ctaAction: ctaAction,
                closeAction: closeAction,
                priority: .high
            )
        )
    }
}

// MARK: - Passphrase Banner

private extension MessagesStateManager {
    func enqueuePassphraseBannerIfNeeded(ctaAction: @escaping @Sendable () -> Void) {
        guard !hasMessages(withPriority: .low) else { return }

        let titleText = "passphraseOverlay.connected".localizedString
            + "\n"
            + "passphraseOverlay.secureAccess".localizedString
            + " 🔒"

        addAndProcess(
            SnackBarMessage(
                text: titleText,
                style: .passphrase,
                ctaText: "passphraseOverlay.backup.line1".localizedString
                    + "\n"
                    + "passphraseOverlay.backup.line2".localizedString,
                ctaAction: ctaAction,
                priority: .low
            )
        )
    }
}

// MARK: - System Messages

private extension MessagesStateManager {
    func fetchSystemMessages() {
        Task { [weak self] in
            guard let self else { return }
            do {
                let newMessages: [NymNetworkMessage]
                #if os(iOS)
                newMessages = configurationManager.networkEnv()?
                    .systemMessages()
                    .compactMap { NymNetworkMessage(name: $0.name, message: $0.message, properties: $0.properties) }
                ?? []
                #elseif os(macOS)
                newMessages = try await grpcManager.fetchSystemMessages()
                #endif
                await updateMessages(with: newMessages)
            } catch {
                logger.error("Failed to fetch system messages: \(error)")
            }
        }
    }

    func updateMessages(with newMessages: [NymNetworkMessage]) async {
        await MainActor.run {
            let snackMessages = newMessages.map {
                SnackBarMessage(text: $0.message, style: .info)
            }
            messages.append(contentsOf: snackMessages)
        }
    }
}
