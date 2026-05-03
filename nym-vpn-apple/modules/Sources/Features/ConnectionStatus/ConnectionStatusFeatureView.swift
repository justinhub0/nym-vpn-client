import Components
import ComposableArchitecture
import SwiftUI

// MARK: - ConnectionStatusFeatureView

/// Renders the `ArcProgressView` driven by `ConnectionStatusFeature`.
///
/// The visual `mode` lives on the reducer's `State` (so the queue clock can
/// pick the right per-step duration). Parents that need to vary the mode at
/// runtime mutate `store.mode` directly via the parent reducer.
public struct ConnectionStatusFeatureView: View {
    public let store: StoreOf<ConnectionStatusFeature>

    public init(store: StoreOf<ConnectionStatusFeature>) {
        self.store = store
    }

    public var body: some View {
        ArcProgressView(state: store.arcProgressState, mode: store.mode)
            .task { await store.send(.task).finish() }
    }
}
