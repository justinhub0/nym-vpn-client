#if os(iOS)
import UIKit
#endif
import Constants
import Dependencies
import ExternalLinkClient

@MainActor public final class ExternalLinkManager: ObservableObject {
    @Dependency(\.externalLinkClient) private var client

    public static let shared = ExternalLinkManager()

    private init() {
        #if os(iOS)
        Task { @MainActor [weak self] in
            guard let self else { return }
            for await url in client.observeInAppSafariURL() {
                self.inAppSafariURL = url
            }
        }
        #endif
    }

#if os(iOS)
    @Published public var inAppSafariURL: InAppSafariURL?

    public func openExternalURL(urlString: String?) throws {
        guard let urlString, let url = URL(string: urlString) else {
            throw GeneralNymError.invalidUrl
        }
        openExternalURL(url)
    }

    public func openExternalURL(_ url: URL) {
        client.openExternal(url)
    }

    public func openInAppBrowser(urlString: String?) throws {
        guard let urlString, let url = URL(string: urlString) else {
            throw GeneralNymError.invalidUrl
        }
        openInAppBrowser(url)
    }

    public func openInAppBrowser(_ url: URL) {
        client.openInBrowser(url)
    }
#endif

#if os(macOS)
    public func openExternalURL(urlString: String?) throws {
        guard let urlString, let url = URL(string: urlString) else {
            throw GeneralNymError.invalidUrl
        }
        openExternalURL(url)
    }

    public func openExternalURL(_ url: URL) {
        client.openExternal(url)
    }
#endif
}
