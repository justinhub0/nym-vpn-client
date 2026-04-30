import Components
import ComposableArchitecture
import SwiftUI

public struct PassphraseSignInFeatureView: View {
    @Bindable var store: StoreOf<PassphraseSignInFeature>
    @Environment(\.colorScheme)
    private var colorScheme

    public init(store: StoreOf<PassphraseSignInFeature>) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: NymSpacing.section) {
            header
            heading
            textArea
            loginButton
        }
        .padding(.horizontal, NymSpacing.default)
        .padding(.vertical, NymSpacing.section)
    }
}

// MARK: - Preview

#Preview {
    PassphraseSignInFeatureView(
        store: Store(initialState: PassphraseSignInFeature.State()) {
            PassphraseSignInFeature()
        }
    )
    .background(Color.Nym.backgroundCard)
}

// MARK: - View helpers

private extension PassphraseSignInFeatureView {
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
        Text("passphraseSignIn.heading".localizedString)
            .nymTextStyle(.titleScreen)
            .foregroundStyle(Color.Nym.textPrimary)
            .multilineTextAlignment(.center)
    }

    var textArea: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $store.passphraseText)
                .frame(height: 127)
                .padding(NymSpacing.sm)
                .scrollContentBackground(.hidden)
                .background(Color.Nym.backgroundCard)
                .foregroundStyle(Color.Nym.textPrimary)
                .nymTextStyle(.bodyDefault)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(borderColor, lineWidth: 1)
                )
            if store.passphraseText.isEmpty {
                Text("passphraseSignIn.textArea.placeholder".localizedString)
                    .nymTextStyle(.bodyDefault)
                    .foregroundStyle(Color.Nym.textSecondary)
                    .padding(.top, NymSpacing.sm + 8)
                    .padding(.leading, NymSpacing.sm + 4)
                    .allowsHitTesting(false)
            }
        }
    }

    @ViewBuilder
    var loginButton: some View {
        if store.submissionState == .loading {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.Nym.gray1)
                    .frame(height: 45)
                ProgressView()
                    .tint(Color.Nym.gray12)
            }
        } else {
            NymButton("passphraseSignIn.loginButton".localizedString, style: .primary) {
                store.send(.loginButtonTapped)
            }
        }
    }

    var borderColor: Color {
        if store.submissionState == .failed {
            return Color.Nym.error
        }
        return colorScheme == .dark
            ? Color.white.opacity(0.4)
            : Color.Nym.textPrimary.opacity(0.3)
    }
}
