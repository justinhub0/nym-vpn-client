import Components
import ComposableArchitecture
import LegacyComponents
import ProcessingAccountFeature
import SwiftUI

public struct GeneratePassphraseFeatureView: View {
    @Bindable var store: StoreOf<GeneratePassphraseFeature>

    public init(store: StoreOf<GeneratePassphraseFeature>) {
        self.store = store
    }

    public var body: some View {
        ZStack {
            content
            if let processingStore = store.scope(
                state: \.destination?.processingAccount,
                action: \.destination.processingAccount
            ) {
                ProcessingAccountFeatureView(store: processingStore)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: store.destination != nil)
    }

    @ViewBuilder
    private var content: some View {
        VStack(spacing: 0) {
            navbar
            Spacer()
                .frame(height: 24)

            VStack(spacing: 0) {
                OldStepView(stepCount: 3, currentStep: store.currentStep)
                Spacer()
                OldWaveDotsView()
                Spacer()
                    .frame(height: 16)
                OldSwitchingTitlesView(
                    pairs: [
                        (
                            "generatePassphrase.title1".localizedString,
                            "generatePassphrase.subtitle1".localizedString
                        ),
                        (
                            "generatePassphrase.title2".localizedString,
                            "generatePassphrase.subtitle2".localizedString
                        ),
                        (
                            "generatePassphrase.title3".localizedString,
                            "generatePassphrase.subtitle3".localizedString
                        )
                    ],
                    onDidFinishAnimating: { store.send(.animationDidFinish(true)) },
                    timerDidTick: { store.send(.animationDidAdvance) }
                )
                Spacer()
            }
            .frame(maxWidth: 450)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            OldNymColor.background
                .ignoresSafeArea()
        }
        .alert($store.scope(state: \.alert, action: \.alert))
        .task {
            await store.send(.task).finish()
        }
    }

    @ViewBuilder
    private var navbar: some View {
        HStack {
            Button {
                store.send(.closeButtonTapped)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(OldNymColor.secondaryText)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            Spacer()
        }
        .frame(height: 64)
    }
}
