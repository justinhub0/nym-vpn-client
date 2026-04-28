import Components
import ComposableArchitecture
import SignInFeature
import SignUpFeature
import SwiftUI

public struct WelcomeFeatureView: View {
    @Bindable var store: StoreOf<WelcomeFeature>
    @State private var cardHeight: CGFloat?

    public init(store: StoreOf<WelcomeFeature>) {
        self.store = store
    }

    public var body: some View {
        ZStack(alignment: .top) {
            if store.destination == nil {
                welcomeRoot
                    .fixedSize(horizontal: false, vertical: true)
                    .trackHeight { cardHeight = $0 }
                    .transition(.asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            }
            if let destinationStore = store.scope(state: \.destination, action: \.destination.presented) {
                destinationView(store: destinationStore)
                    .fixedSize(horizontal: false, vertical: true)
                    .trackHeight { cardHeight = $0 }
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .trailing).combined(with: .opacity)
                    ))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: cardHeight)
        .animation(.easeInOut(duration: 0.3), value: store.destination == nil)
        .clipped()
    }
}

// MARK: - Preview

#Preview {
    WelcomeFeatureView(
        store: Store(initialState: WelcomeFeature.State()) {
            WelcomeFeature()
        }
    )
    .background(Color.Nym.backgroundCard)
}

// MARK: - View helpers

private extension WelcomeFeatureView {
    var welcomeRoot: some View {
        VStack(spacing: NymSpacing.section) {
            logo
            heading
            subtitle
            buttons
            tosFooter
        }
        .padding(.horizontal, NymSpacing.component)
        .padding(.vertical, NymSpacing.section)
    }

    var logo: some View {
        GenericImage(imageName: "logoText")
            .frame(width: 100, height: 27)
    }

    var heading: some View {
        Text("welcome.heading".localizedString)
            .nymTextStyle(.titleScreen)
            .foregroundStyle(Color.Nym.textPrimary)
            .multilineTextAlignment(.center)
    }

    var subtitle: some View {
        Text("welcome.subtitle".localizedString)
            .nymTextStyle(.bodyDefault)
            .foregroundStyle(Color.Nym.textSecondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, NymSpacing.component)
    }

    var buttons: some View {
        VStack(spacing: NymSpacing.component) {
            NymButton("welcome.signUp".localizedString, style: .primary) {
                store.send(.signUpButtonTapped)
            }
            NymButton("welcome.signIn".localizedString, style: .primary) {
                store.send(.signInButtonTapped)
            }
        }
    }

    var tosFooter: some View {
        (
            Text("welcome.tos.prefix".localizedString)
            + Text("welcome.tos.terms".localizedString).bold()
            + Text("welcome.tos.and".localizedString)
            + Text("welcome.tos.privacyPolicy".localizedString).bold()
        )
        .nymTextStyle(.bodySmall)
        .foregroundStyle(Color.Nym.textSecondary)
        .multilineTextAlignment(.center)
    }

    @ViewBuilder
    func destinationView(store: Store<WelcomeDestination.State, WelcomeDestination.Action>) -> some View {
        switch store.case {
        case .signIn(let signInStore):
            SignInFeatureView(store: signInStore)
        case .signUp(let signUpStore):
            SignUpFeatureView(store: signUpStore)
        }
    }
}

// MARK: - trackHeight helper

private extension View {
    /// Reports the view's rendered height via `action` whenever it changes,
    /// using a background GeometryReader. Height changes are reported
    /// without their own animation transaction so the caller's enclosing
    /// `.animation(value:)` modifier drives the transition cleanly.
    func trackHeight(action: @escaping (CGFloat) -> Void) -> some View {
        background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { action(geo.size.height) }
                    .onChange(of: geo.size.height) { _, newHeight in action(newHeight) }
            }
        )
    }
}
