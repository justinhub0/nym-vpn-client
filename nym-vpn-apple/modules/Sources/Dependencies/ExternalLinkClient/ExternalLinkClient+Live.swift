import Dependencies
import Foundation
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - DependencyKey

extension ExternalLinkClient: DependencyKey {
    public static var liveValue: ExternalLinkClient {
        #if os(iOS)
        let manager = ExternalLinkStateManager.shared
        return ExternalLinkClient(
            openExternal: { url in
                Task { @MainActor in UIApplication.shared.open(url) }
            },
            openInBrowser: { url in
                guard let scheme = url.scheme?.lowercased(), scheme == "https" else {
                    Task { @MainActor in UIApplication.shared.open(url) }
                    return
                }
                Task { @MainActor in manager.setInAppSafariURL(InAppSafariURL(url: url)) }
            },
            observeInAppSafariURL: { manager.makeStream() }
        )
        #else
        return ExternalLinkClient(
            openExternal: { url in
                Task { NSWorkspace.shared.open(url) }
            },
            openInBrowser: { _ in },
            observeInAppSafariURL: { .never }
        )
        #endif
    }
}

// MARK: - ExternalLinkStateManager (iOS)

#if os(iOS)
@MainActor private final class ExternalLinkStateManager {
    static let shared = ExternalLinkStateManager()
    private init() {}

    private var subscribers: [UUID: AsyncStream<InAppSafariURL?>.Continuation] = [:]

    nonisolated func makeStream() -> AsyncStream<InAppSafariURL?> {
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

    func setInAppSafariURL(_ url: InAppSafariURL?) {
        for continuation in subscribers.values {
            continuation.yield(url)
        }
    }
}
#endif
