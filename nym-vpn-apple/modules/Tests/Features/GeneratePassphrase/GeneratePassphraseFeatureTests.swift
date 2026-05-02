import ComposableArchitecture
import Foundation
import ProcessingAccountFeature
import Testing

@testable import GeneratePassphraseFeature

@MainActor
@Suite("GeneratePassphraseFeature")
struct GeneratePassphraseFeatureTests {
    @Test("animationDidAdvance increments currentStep")
    func animationAdvancesStep() async {
        let store = TestStore(initialState: GeneratePassphraseFeature.State()) {
            GeneratePassphraseFeature()
        }

        await store.send(.animationDidAdvance) {
            $0.currentStep = 2
        }
        await store.send(.animationDidAdvance) {
            $0.currentStep = 3
        }
    }

    @Test("registerResponse success + animationDidFinish navigates to ProcessingAccount")
    func registerThenAnimationNavigates() async {
        let store = TestStore(initialState: GeneratePassphraseFeature.State()) {
            GeneratePassphraseFeature()
        }

        await store.send(.registerResponse(.success(()))) {
            $0.didRegisterAccount = true
        }
        await store.send(.animationDidFinish(true)) {
            $0.didFinishAnimatingText = true
            $0.destination = .processingAccount(ProcessingAccountFeature.State())
        }
    }

    @Test("animationDidFinish before register succeeds does not navigate")
    func animationFirstThenRegisterAlsoNavigates() async {
        let store = TestStore(initialState: GeneratePassphraseFeature.State()) {
            GeneratePassphraseFeature()
        }

        await store.send(.animationDidFinish(true)) {
            $0.didFinishAnimatingText = true
        }
        await store.send(.registerResponse(.success(()))) {
            $0.didRegisterAccount = true
            $0.destination = .processingAccount(ProcessingAccountFeature.State())
        }
    }

    @Test("registerResponse failure surfaces an alert")
    func registerFailurePresentsAlert() async {
        struct BoomError: LocalizedError {
            var errorDescription: String? { "Boom" }
        }

        let store = TestStore(
            initialState: GeneratePassphraseFeature.State()
        ) {
            GeneratePassphraseFeature()
        }
        store.exhaustivity = .off

        await store.send(.registerResponse(.failure(BoomError())))
        #expect(store.state.alert != nil)
        #expect(store.state.didRegisterAccount == false)
        #expect(store.state.isRegistering == false)
    }
}
