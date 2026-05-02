import ComposableArchitecture
import Foundation
import Testing

@testable import ProcessingAccountFeature

@MainActor
@Suite("ProcessingAccountFeature")
struct ProcessingAccountFeatureTests {
    @Test("animationDidAdvance increments currentStep")
    func animationAdvancesStep() async {
        let store = TestStore(initialState: ProcessingAccountFeature.State()) {
            ProcessingAccountFeature()
        }

        await store.send(.animationDidAdvance) {
            $0.currentStep = 2
        }
    }

    @Test("accountBecameActive + animationDidFinish triggers .finished")
    func bothConditionsTriggerFinish() async {
        let store = TestStore(initialState: ProcessingAccountFeature.State()) {
            ProcessingAccountFeature()
        }

        await store.send(.accountBecameActive) {
            $0.didBecomeActive = true
        }
        await store.send(.animationDidFinish(true)) {
            $0.didFinishAnimatingText = true
        }
        await store.receive(\.finished)
    }

    @Test("animationDidFinish alone does not trigger .finished")
    func animationAloneDoesNotFinish() async {
        let store = TestStore(initialState: ProcessingAccountFeature.State()) {
            ProcessingAccountFeature()
        }

        await store.send(.animationDidFinish(true)) {
            $0.didFinishAnimatingText = true
        }
    }
}
