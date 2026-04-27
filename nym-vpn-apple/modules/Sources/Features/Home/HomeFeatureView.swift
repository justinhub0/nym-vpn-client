import Components
import ComposableArchitecture
import LoginFeature
import OneClickFeature
import SwiftUI

public struct HomeFeatureView: View {
    @Bindable var store: StoreOf<HomeFeature>

    public init(store: StoreOf<HomeFeature>) {
        self.store = store
    }

    public var body: some View {
        ZStack {
            Color.Nym.background.ignoresSafeArea()
            VStack {
                navigationBar
                Spacer()
            }
            .overlay {
                drawerToggleButtons
            }
            DrawerView(tag: drawerTag, onTransitionCompleted: { store.send(.drawerTransitionCompleted) }) {
                drawerContent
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
    // TODO: Remove — temporary buttons for drawer switching demo
    var drawerToggleButtons: some View {
        HStack(spacing: NymSpacing.m) {
            NymButton("home.drawerToggle.login".localizedString, style: store.drawerContent.is(\.login) ? .primary : .secondary) {
                store.send(.drawerLoginButtonTapped)
            }
            NymButton("home.drawerToggle.oneClick".localizedString, style: store.drawerContent.is(\.oneClick) ? .primary : .secondary) {
                store.send(.drawerOneClickButtonTapped)
            }
        }
        .padding(.horizontal, NymSpacing.l)
        .padding(.bottom, NymSpacing.section)
    }

    enum DrawerTag: Hashable {
        case login
        case oneClick
    }

    var drawerTag: DrawerTag {
        switch store.pendingDrawerContent ?? store.drawerContent {
        case .login: .login
        case .oneClick: .oneClick
        }
    }

    @ViewBuilder
    var drawerContent: some View {
        switch store.scope(state: \.drawerContent, action: \.drawerContent).case {
        case .login(let loginStore):
            LoginFeatureView(store: loginStore)
        case .oneClick(let oneClickStore):
            OneClickFeatureView(store: oneClickStore)
        }
    }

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
                accessibilityLabel: "home.navigationBar.theme.accessibilityLabel".localizedString
            ) {
                store.send(.leadingButtonTapped)
            }
            .padding(.leading, NymSpacing.s)
            Spacer()
            ImageButton(
                systemImageName: "gear",
                imageSize: Constants.NavigationBar.TrailingIcon.size,
                accessibilityLabel: "home.navigationBar.settings.accessibilityLabel".localizedString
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
