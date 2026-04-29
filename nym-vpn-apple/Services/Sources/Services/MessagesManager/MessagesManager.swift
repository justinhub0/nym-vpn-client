import Dependencies
import Foundation
import MessageModels
import MessagesManagerClient

@MainActor public final class MessagesManager: ObservableObject {
    @Dependency(\.messagesManager) private var client

    public static let shared = MessagesManager()
    private init() {}

    @Published public var currentMessage: SnackBarMessage?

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
                    case .currentMessageChanged(let message):
                        currentMessage = message
                    }
                }
            }
        }
    }

    public func processMessages() { client.processMessages() }
    public func messageDidClose() { client.messageDidClose() }
    public func addAndProcess(_ message: SnackBarMessage) { client.addAndProcess(message) }
    public func hasMessages(withPriority priority: BannerPriority) -> Bool {
        client.hasMessages(priority)
    }
    public func removeMessages(withPriority priority: BannerPriority) {
        client.removeMessages(priority)
    }
    public func configurePassphraseBanner(ctaAction: @escaping () -> Void) {
        client.configurePassphraseBanner(ctaAction)
    }
    public func enqueueExpiryBanner(
        subtitle: String,
        ctaAction: @escaping () -> Void,
        closeAction: @escaping () -> Void
    ) {
        client.enqueueExpiryBanner(subtitle, ctaAction, closeAction)
    }
}
