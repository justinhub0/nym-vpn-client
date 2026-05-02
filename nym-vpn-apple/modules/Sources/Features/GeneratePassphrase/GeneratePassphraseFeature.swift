import Components
import ComposableArchitecture
import CredentialsManagerClient
import Foundation
import ProcessingAccountFeature

@Reducer
public struct GeneratePassphraseFeature {
    @ObservableState
    public struct State: Equatable {
        @Presents var alert: AlertState<Action.Alert>?
        var currentStep: Int = 1
        @Presents var destination: Destination.State?
        var didFinishAnimatingText: Bool = false
        var didRegisterAccount: Bool = false
        var isRegistering: Bool = false

        public init() {}
    }

    public enum Action {
        case alert(PresentationAction<Alert>)
        case animationDidAdvance
        case animationDidFinish(Bool)
        case closeButtonTapped
        case destination(PresentationAction<Destination.Action>)
        case registerResponse(Result<Void, any Error>)
        case task

        public enum Alert: Equatable {
            case retryTapped
        }
    }

    @Reducer
    public enum Destination {
        case processingAccount(ProcessingAccountFeature)
    }
    @Dependency(\.credentialsManager)
    var credentialsManager
    @Dependency(\.dismiss)
    var dismiss

    enum CancelID { case register }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .alert(.presented(.retryTapped)):
                state.alert = nil
                return .send(.task)
            case .alert:
                return .none
            case .animationDidAdvance:
                state.currentStep += 1
                return .none
            case .animationDidFinish(let didFinish):
                state.didFinishAnimatingText = didFinish
                return advanceIfReady(state: &state)
            case .closeButtonTapped:
                return .run { _ in await dismiss() }
            case .destination(.dismiss):
                return .run { _ in await dismiss() }
            case .destination:
                return .none
            case .registerResponse(.success):
                state.didRegisterAccount = true
                state.isRegistering = false
                return advanceIfReady(state: &state)
            case .registerResponse(.failure(let error)):
                state.didRegisterAccount = false
                state.isRegistering = false
                state.alert = AlertState {
                    TextState(error.localizedDescription)
                } actions: {
                    ButtonState(role: .cancel, action: .retryTapped) {
                        TextState("retry".localizedString)
                    }
                }
                return .none
            case .task:
                guard !state.isRegistering else { return .none }
                state.isRegistering = true
                return .run { send in
                    do {
                        let isCredentialImported = await credentialsManager.isValidCredentialImported()
                        if !isCredentialImported {
                            try await credentialsManager.createMnemonic()
                        }
                        try await credentialsManager.registerAccount()
                        await send(.registerResponse(.success(())))
                    } catch is CancellationError {
                        return
                    } catch {
                        await send(.registerResponse(.failure(error)))
                    }
                }
                .cancellable(id: CancelID.register, cancelInFlight: true)
            }
        }
        .ifLet(\.$alert, action: \.alert)
        .ifLet(\.$destination, action: \.destination)
    }

    private func advanceIfReady(state: inout State) -> Effect<Action> {
        guard state.didRegisterAccount, state.didFinishAnimatingText else { return .none }
        guard state.destination == nil else { return .none }
        state.destination = .processingAccount(ProcessingAccountFeature.State())
        return .none
    }
}

extension GeneratePassphraseFeature.Destination.State: Equatable {}

