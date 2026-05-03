import AccountAndDevicesFeature
import AppSettingsCore
import Components
import ComposableArchitecture
import ConnectionStatusFeature
import GeneratePassphraseFeature
import OneClickFeature
import ProcessingAccountFeature
import SantasFeature
import SettingsListFeature
import Sharing
import SignUpFeature
import SwiftUI
import WelcomeFeature

public struct AppFeatureView: View {
    @Bindable var store: StoreOf<AppFeature>
    @Shared(.currentAppearance) var currentAppearance
    @Shared(.oneClickSpeedMode) var speedMode
    @Environment(\.colorScheme)
    var colorScheme

    public init(store: StoreOf<AppFeature>) {
        self.store = store
    }

    public var body: some View {
        NavigationStack(path: $store.scope(state: \.path, action: \.path)) {
            ZStack {
                (colorScheme == .light ? Color(red: 0.835, green: 0.835, blue: 0.835) : Color.Nym.background)
                    .ignoresSafeArea()
                connectionStatusBackdrop
                VStack {
                    navigationBar
                    Spacer()
                }
                if let contentStore = store.scope(state: \.drawerContent, action: \.drawerContent) {
                    DrawerView(
                        tag: drawerTag,
                        onTransitionCompleted: { store.send(.drawerTransitionCompleted) },
                        content: {
                            switch contentStore.case {
                            case .welcome(let welcomeStore):
                                WelcomeFeatureView(store: welcomeStore)
                            case .oneClick(let oneClickStore):
                                OneClickFeatureView(store: oneClickStore)
                            }
                        }
                    )
                    .transition(.move(edge: .bottom))
                }
                #if os(iOS)
                signUpFullScreenOverlay
                #endif
            }
            .animation(.spring(duration: 0.35), value: store.drawerContent == nil)
        } destination: { store in
            switch store.case {
            case .accountAndDevices(let accountStore):
                AccountAndDevicesFeatureView(store: accountStore)
            case .santasMenu(let santasStore):
                SantasFeatureView(store: santasStore)
            case .settings(let settingsStore):
                SettingsListFeatureView(store: settingsStore)
            }
        }
        .task { await store.send(.onTask).finish() }
        .nymSnackbar(store: $store.scope(state: \.$snackbar, action: \.snackbar))
        .preferredColorScheme(currentAppearance.colorScheme)
    }
}

// MARK: - Preview

#Preview {
    AppFeatureView(
        store: Store(initialState: AppFeature.State()) {
            AppFeature()
        }
    )
}

// MARK: - View helpers

private extension AppFeatureView {
    /// Centered arc-progress animation, rendered behind the drawer once the
    /// user is signed in (i.e. drawer content is `.oneClick`). Sits above the
    /// background color and below the drawer in the ZStack.
    @ViewBuilder
    var connectionStatusBackdrop: some View {
        if store.drawerContent?.is(\.oneClick) == true {
            ConnectionStatusFeatureView(
                store: store.scope(state: \.connectionStatus, action: \.connectionStatus)
            )
            .onAppear { store.send(.connectionStatus(.setMode(arcMode(for: speedMode)))) }
            .onChange(of: speedMode) { _, newValue in
                store.send(.connectionStatus(.setMode(arcMode(for: newValue))))
            }
            .transition(.opacity)
        }
    }

    private func arcMode(for speed: OneClickFeature.SpeedMode) -> ArcProgressMode {
        speed == .anonymous ? .anonymous : .fast
    }

    #if os(iOS)
    /// iOS-only full-screen overlay for the anonymous-sign-up flow.
    /// The overlay reaches in via deep store scoping so that the
    /// `GeneratePassphrase` / `ProcessingAccount` views escape the
    /// drawer/card clipping that would otherwise crop them.
    @ViewBuilder
    var signUpFullScreenOverlay: some View {
        if let drawerStore = store.scope(state: \.drawerContent, action: \.drawerContent),
           case .welcome(let welcomeStore) = drawerStore.case,
           let welcomeDestStore = welcomeStore.scope(
            state: \.destination,
            action: \.destination.presented
           ),
           case .signUp(let signUpStore) = welcomeDestStore.case {
            ZStack {
                if let generateStore = signUpStore.scope(
                    state: \.destination?.generatePassphrase,
                    action: \.destination.generatePassphrase
                ) {
                    GeneratePassphraseFeatureView(store: generateStore)
                        .transition(.opacity)
                        .zIndex(1)
                }
                if let processingStore = signUpStore.scope(
                    state: \.destination?.processingAccount,
                    action: \.destination.processingAccount
                ) {
                    ProcessingAccountFeatureView(store: processingStore)
                        .transition(.opacity)
                        .zIndex(2)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: signUpStore.destination != nil)
        }
    }
    #endif

    enum DrawerTag: Hashable {
        case welcome
        case oneClick
    }

    var drawerTag: DrawerTag {
        switch store.pendingDrawerContent ?? store.drawerContent {
        case .some(.welcome), .none: .welcome
        case .some(.oneClick): .oneClick
        }
    }

    var shouldShowLogo: Bool {
        guard let content = store.pendingDrawerContent ?? store.drawerContent else { return false }
        return !content.is(\.welcome)
    }

    enum Constants {
        enum NavigationBar {
            static let heightWithLogo: CGFloat = 86
            static let heightWithoutLogo: CGFloat = 64

            enum LeadingIcon {
                static let size: CGFloat = 24
            }

            enum Logo {
                static let width: CGFloat = 120
            }

            enum TrailingIcon {
                static let size: CGFloat = 24
            }
        }
    }

    var navigationBar: some View {
        HStack(alignment: .center) {
            ImageButton(
                systemImageName: colorScheme == .light ? "sun.max" : "moon.circle",
                imageSize: Constants.NavigationBar.LeadingIcon.size,
                accessibilityLabel: "home.navigationBar.theme.accessibilityLabel".localizedString
            ) {
                store.send(.leadingButtonTapped)
            }
            .padding(.leading, NymSpacing.sm)
            Spacer()
            ImageButton(
                systemImageName: "gear",
                imageSize: Constants.NavigationBar.TrailingIcon.size,
                accessibilityLabel: "home.navigationBar.settings.accessibilityLabel".localizedString
            ) {
                store.send(.trailingButtonTapped)
            }
            .padding(.leading, NymSpacing.sm)
        }
        .frame(height: shouldShowLogo
            ? Constants.NavigationBar.heightWithLogo
            : Constants.NavigationBar.heightWithoutLogo
        )
        .padding(.horizontal, NymSpacing.component)
        .padding(.vertical, NymSpacing.sm)
        .overlay {
            if shouldShowLogo {
                GenericImage(imageName: "logoText")
                    .frame(width: Constants.NavigationBar.Logo.width)
                    .allowsHitTesting(false)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .clipped()
        .background((colorScheme == .light ? Color.white : Color.Nym.background).ignoresSafeArea(edges: .top))
        .animation(.easeInOut(duration: 0.35), value: shouldShowLogo)
    }
}
