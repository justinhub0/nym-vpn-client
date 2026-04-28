import Components
import ComposableArchitecture
import SwiftUI

public struct SignUpFeatureView: View {
    let store: StoreOf<SignUpFeature>

    public init(store: StoreOf<SignUpFeature>) {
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
        .frame(maxWidth: .infinity)
        .padding(.horizontal, NymSpacing.default)
        .padding(.vertical, NymSpacing.section)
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
