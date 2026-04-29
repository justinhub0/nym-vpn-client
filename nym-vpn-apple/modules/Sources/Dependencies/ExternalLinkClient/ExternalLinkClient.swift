import Dependencies
import DependenciesMacros
import Foundation

// MARK: - ExternalLinkClient

@DependencyClient
public struct ExternalLinkClient: Sendable {
    // MARK: URL opening

    public var openExternal: @Sendable (_ url: URL) -> Void = { _ in }

    // iOS: opens URL in the in-app Safari browser; no-op on macOS
    public var openInBrowser: @Sendable (_ url: URL) -> Void = { _ in }

    // MARK: State observation — in-app browser URL (iOS only; always .never on macOS)

    public var observeInAppSafariURL: @Sendable () -> AsyncStream<InAppSafariURL?> = { .never }
}

// MARK: - InAppSafariURL

public struct InAppSafariURL: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let url: URL

    public init(url: URL) {
        self.id = UUID()
        self.url = url
    }
}

// MARK: - TestDependencyKey

extension ExternalLinkClient: TestDependencyKey {
    public static var testValue: ExternalLinkClient { ExternalLinkClient() }
}

// MARK: - DependencyValues

extension DependencyValues {
    public var externalLinkClient: ExternalLinkClient {
        get { self[ExternalLinkClient.self] }
        set { self[ExternalLinkClient.self] = newValue }
    }
}
