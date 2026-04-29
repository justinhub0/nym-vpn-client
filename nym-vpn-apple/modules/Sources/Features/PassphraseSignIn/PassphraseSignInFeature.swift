import ComposableArchitecture
import CredentialsManagerClient

@Reducer
public struct PassphraseSignInFeature {
    @ObservableState
    public struct State: Equatable {
        var passphraseText: String = ""

        public init() {}
    }

    public enum Action: BindableAction {
        case backButtonTapped
        case binding(BindingAction<State>)
        case clearPassphraseText
        case loginButtonTapped
        case loginFailed
        case loginSucceeded
    }

    enum CancelID { case login }

    @Dependency(\.credentialsManager)
    var credentialsManager
    @Dependency(\.dismiss)
    var dismiss

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .backButtonTapped:
                return .run { _ in await dismiss() }
            case .binding:
                return .none
            case .clearPassphraseText:
                state.passphraseText = ""
                return .none
            case .loginButtonTapped:
                let credential = state.passphraseText.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !credential.isEmpty else { return .none }
                return .run { send in
                    do {
                        try await credentialsManager.addCredential(credential)
                        await send(.loginSucceeded)
                    } catch {
                        await send(.loginFailed)
                    }
                }
                .cancellable(id: CancelID.login, cancelInFlight: true)
            case .loginFailed:
                return .none
            case .loginSucceeded:
                return .none
            }
        }
    }
}
