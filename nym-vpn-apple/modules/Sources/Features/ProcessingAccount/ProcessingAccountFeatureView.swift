import Components
import ComposableArchitecture
import LegacyComponents
import SwiftUI

public struct ProcessingAccountFeatureView: View {
    @Bindable var store: StoreOf<ProcessingAccountFeature>

    public init(store: StoreOf<ProcessingAccountFeature>) {
        self.store = store
    }

    public var body: some View {
        VStack(alignment: .center, spacing: 0) {
            Spacer()
                .frame(height: 24)

            OldStepView(stepCount: 4, currentStep: store.currentStep)
            Spacer()
            OldWaveDotsView()
            Spacer()
                .frame(height: 16)
            OldSwitchingTitlesView(
                pairs: [
                    (
                        "processingAccount.title2".localizedString,
                        "processingAccount.subtitle2".localizedString
                    ),
                    (
                        "processingAccount.title3".localizedString,
                        "processingAccount.subtitle3".localizedString
                    ),
                    (
                        "processingAccount.title4".localizedString,
                        "processingAccount.subtitle4".localizedString
                    ),
                    (
                        "processingAccount.title5".localizedString,
                        "processingAccount.subtitle5".localizedString
                    )
                ],
                onDidFinishAnimating: { store.send(.animationDidFinish(true)) },
                timerDidTick: { store.send(.animationDidAdvance) }
            )
            Spacer()
        }
        .frame(maxWidth: 450)
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            OldNymColor.background
                .ignoresSafeArea()
        }
        .task {
            await store.send(.task).finish()
        }
    }
}
