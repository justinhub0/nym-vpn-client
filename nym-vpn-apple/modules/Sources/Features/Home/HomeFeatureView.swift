import Components
import ComposableArchitecture
import SwiftUI

public struct HomeFeatureView: View {
    @Bindable var store: StoreOf<HomeFeature>
    
    public init(store: StoreOf<HomeFeature>) {
        self.store = store
    }
    
    public var body: some View {
        ZStack {
            VStack {
                navigationBar
                Spacer()
            }
        }
    }
}

// MARK: - Preview

#Preview {
    HomeFeatureView(
        store: Store(initialState: HomeFeature.State()) {
            HomeFeature()
        }
    )
}

// MARK: - View helpers

private extension HomeFeatureView {
    enum Constants {
        enum NavigationBar {
            static let height: CGFloat = 86
            
            enum LeadingIcon {
                static let size: CGFloat = 29
            }
            
            enum Logo {
                static let width: CGFloat = 120
            }
            
            enum TrailingIcon {
                static let size: CGFloat = 36
            }
        }
    }
    
    var navigationBar: some View {
        HStack(alignment: .center) {
            ImageButton(
                systemImageName: "moon.circle",
                imageSize: Constants.NavigationBar.LeadingIcon.size,
                accessibilityLabel: "Theme"
            ) {
                store.send(.leadingButtonTapped)
            }
            .padding(.leading, NymSpacing.s)
            Spacer()
            ImageButton(
                systemImageName: "gear",
                imageSize: Constants.NavigationBar.TrailingIcon.size,
                accessibilityLabel: "Settings"
            ) {
                store.send(.trailingButtonTapped)
            }
            .padding(.leading, NymSpacing.s)
        }
        .frame(height: Constants.NavigationBar.height)
        .padding(.horizontal, NymSpacing.component)
        .padding(.vertical, NymSpacing.s)
        .overlay {
            GenericImage(imageName: "logoText")
                .frame(width: Constants.NavigationBar.Logo.width)
        }
    }
}
