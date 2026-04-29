import Dependencies
import Foundation
import HapticsClient

@MainActor public final class ImpactGenerator: ObservableObject {
    @Dependency(\.hapticsClient) private var client

    public static let shared = ImpactGenerator()
    private init() {}

    public func softImpact() { client.softImpact() }
    public func impact() { client.impact() }
    public func success() { client.success() }
    public func error() { client.error() }
    public func warning() { client.warning() }
}
