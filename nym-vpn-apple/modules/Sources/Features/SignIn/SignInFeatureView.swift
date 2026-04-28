import Components
import ComposableArchitecture
import SwiftUI

public struct SignInFeatureView: View {
    let store: StoreOf<SignInFeature>

    public init(store: StoreOf<SignInFeature>) {
        self.store = store
    }

    public var body: some View {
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
}
