import Components
import ComposableArchitecture
import SwiftUI

public struct OneClickFeatureView: View {
    let store: StoreOf<OneClickFeature>

    public init(store: StoreOf<OneClickFeature>) {
        self.store = store
    }

    public var body: some View {
        Text("One-click connect")
            .padding(NymSpacing.section)
    }
}

#Preview {
    OneClickFeatureView(
        store: Store(initialState: OneClickFeature.State()) {
            OneClickFeature()
        }
    )
}
