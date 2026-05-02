import Components
import ComposableArchitecture
import PassphraseSignInFeature
import SwiftUI

public struct SignUpFeatureView: View {
    @Bindable var store: StoreOf<SignUpFeature>
    @State private var cardHeight: CGFloat?

    public init(store: StoreOf<SignUpFeature>) {
        self.store = store
    }

    public var body: some View {
        ZStack(alignment: .top) {
            if !showsCardSwap {
                signUpRoot
                    .fixedSize(horizontal: false, vertical: true)
                    .trackHeight { cardHeight = $0 }
                    .transition(.asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            }
            if let passphraseStore = store.scope(
                state: \.destination?.passphraseSignIn,
                action: \.destination.passphraseSignIn
            ) {
                PassphraseSignInFeatureView(store: passphraseStore)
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
        .animation(.easeInOut(duration: 0.3), value: showsCardSwap)
        .clipped()
    }

    /// True when an in-card destination (currently only `.passphraseSignIn`)
    /// is being shown. The iOS-only `.generatePassphrase` and
    /// `.processingAccount` destinations are presented as full-screen
    /// overlays at `AppFeatureView` level and are intentionally not part of
    /// the in-card swap.
    private var showsCardSwap: Bool {
        if case .passphraseSignIn = store.destination {
            return true
        }
        return false
    }
}

// MARK: - Preview

#Preview {
    SignUpFeatureView(
        store: Store(initialState: SignUpFeature.State()) {
            SignUpFeature()
        }
    )
    .background(Color.Nym.backgroundCard)
}

// MARK: - View helpers

private extension SignUpFeatureView {
    var signUpRoot: some View {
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
        Text("signUp.heading".localizedString)
            .nymTextStyle(.titleScreen)
            .foregroundStyle(Color.Nym.textPrimary)
            .multilineTextAlignment(.center)
    }

    var subtitle: some View {
        Text("signUp.subtitle".localizedString)
            .nymTextStyle(.bodyDefault)
            .foregroundStyle(Color.Nym.textSecondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, NymSpacing.component)
    }

    var buttons: some View {
        VStack(spacing: NymSpacing.component) {
            NymButton("signUp.anonymousAccount".localizedString, style: .primary) {
                store.send(.anonymousAccountButtonTapped)
            }
            NymButton(
                "signUp.signUpWithSocials".localizedString,
                style: .secondary,
                foregroundColor: .Nym.textPrimary,
                borderColor: .Nym.textPrimary,
                trailingSystemImage: "arrow.up.forward.square"
            ) {
                store.send(.signUpWithSocialsButtonTapped)
            }
        }
    }

    var socialsFootnote: some View {
        Text("signUp.socialsFootnote".localizedString)
            .nymTextStyle(.bodySmall)
            .foregroundStyle(Color.Nym.textSecondary)
            .multilineTextAlignment(.center)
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
