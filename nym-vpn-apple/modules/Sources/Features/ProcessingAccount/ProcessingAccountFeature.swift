import ComposableArchitecture
import CredentialsManagerClient
import Foundation

@Reducer
public struct ProcessingAccountFeature {
    @ObservableState
    public struct State: Equatable {
        var currentStep: Int = 1
        var didBecomeActive: Bool = false
        var didFinishAnimatingText: Bool = false

        public init() {}
    }

    public enum Action {
        case accountBecameActive
        case animationDidAdvance
        case animationDidFinish(Bool)
        case finished
        case task
    }

    @Dependency(\.credentialsManager)
    var credentialsManager
    @Dependency(\.dismiss)
    var dismiss

    enum CancelID { case waitUntilActive }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .accountBecameActive:
                state.didBecomeActive = true
                return advanceIfReady(state: &state)
            case .animationDidAdvance:
                state.currentStep += 1
                return .none
            case .animationDidFinish(let didFinish):
                state.didFinishAnimatingText = didFinish
                return advanceIfReady(state: &state)
            case .finished:
                return .run { _ in await dismiss() }
            case .task:
                return .run { send in
                    await credentialsManager.waitUntilActive()
                    await send(.accountBecameActive)
                }
                .cancellable(id: CancelID.waitUntilActive, cancelInFlight: true)
            }
        }
    }

    private func advanceIfReady(state: inout State) -> Effect<Action> {
        guard state.didBecomeActive, state.didFinishAnimatingText else { return .none }
        return .send(.finished)
    }
}
