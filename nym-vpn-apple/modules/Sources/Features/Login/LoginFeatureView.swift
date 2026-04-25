import Components
import ComposableArchitecture
import SwiftUI

public struct LoginFeatureView: View {
    let store: StoreOf<LoginFeature>

    public init(store: StoreOf<LoginFeature>) {
        self.store = store
    }

    public var body: some View {
        Text("Login")
            .padding(NymSpacing.section)
    }
}

#Preview {
    LoginFeatureView(
        store: Store(initialState: LoginFeature.State()) {
            LoginFeature()
        }
    )
}
