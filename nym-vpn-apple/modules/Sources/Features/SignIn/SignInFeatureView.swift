import Components
import ComposableArchitecture
import PassphraseSignInFeature
import SwiftUI

public struct SignInFeatureView: View {
    @Bindable var store: StoreOf<SignInFeature>
    @State private var cardHeight: CGFloat?

    public init(store: StoreOf<SignInFeature>) {
        self.store = store
    }

    public var body: some View {
        ZStack(alignment: .top) {
            if store.destination == nil {
                signInRoot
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
    SignInFeatureView(
        store: Store(initialState: SignInFeature.State()) {
            SignInFeature()
        }
    )
    .background(Color.Nym.backgroundCard)
}

// MARK: - View helpers

private extension SignInFeatureView {
    var signInRoot: some View {
        VStack(spacing: NymSpacing.section) {
            header
            heading
            subtitle
            buttons
            socialsFootnote
        }
        .padding(.horizontal, NymSpacing.default)
        .padding(.vertical, NymSpacing.section)
    }

    var header: some View {
        ZStack {
            GenericImage(imageName: "logoText")
                .frame(width: 100, height: 27)
            HStack {
                Button {
                    store.send(.backButtonTapped)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color.Nym.textPrimary)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                Spacer()
            }
        }
    }

    var heading: some View {
        Text("signIn.heading".localizedString)
            .nymTextStyle(.titleScreen)
            .foregroundStyle(Color.Nym.textPrimary)
            .multilineTextAlignment(.center)
    }

    var subtitle: some View {
        Text("signIn.subtitle".localizedString)
            .nymTextStyle(.bodyDefault)
            .foregroundStyle(Color.Nym.textSecondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, NymSpacing.component)
    }

    var buttons: some View {
        VStack(spacing: NymSpacing.component) {
            NymButton("signIn.loginWith24Words".localizedString, style: .primary) {
                store.send(.loginWith24WordsButtonTapped)
            }
            NymButton(
                "signIn.loginUsingSocials".localizedString,
                style: .secondary,
                foregroundColor: .Nym.textPrimary,
                borderColor: .Nym.textPrimary,
                trailingSystemImage: "arrow.up.forward.square"
            ) {
                store.send(.loginUsingSocialsButtonTapped)
            }
        }
    }

    var socialsFootnote: some View {
        Text("signIn.socialsFootnote".localizedString)
            .nymTextStyle(.bodySmall)
            .foregroundStyle(Color.Nym.textSecondary)
            .multilineTextAlignment(.center)
    }

    @ViewBuilder
    func destinationView(store: Store<SignInDestination.State, SignInDestination.Action>) -> some View {
        switch store.case {
        case .passphraseSignIn(let passphraseStore):
            PassphraseSignInFeatureView(store: passphraseStore)
        }
    }
}

// MARK: - trackHeight helper

private extension View {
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

