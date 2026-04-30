import ComposableArchitecture
import CredentialsManagerClient

@Reducer
public struct PassphraseSignInFeature {
    public enum LoginFailureReason: Equatable {
        case daemonOffline
        case invalidCredential
    }

    enum SubmissionState: Equatable {
        case idle
        case loading
        case failed
    }

    @ObservableState
    public struct State: Equatable {
        var passphraseText: String = ""
        var submissionState: SubmissionState = .idle

        public init() {}
    }

    public enum Action: BindableAction {
        case backButtonTapped
        case binding(BindingAction<State>)
        case clearPassphraseText
        case loginButtonTapped
        case loginFailed(LoginFailureReason)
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
                if state.submissionState == .failed {
                    state.submissionState = .idle
                }
                return .none
            case .clearPassphraseText:
                state.passphraseText = ""
                state.submissionState = .idle
                return .none
            case .loginButtonTapped:
                let credential = state.passphraseText.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !credential.isEmpty else { return .none }
                state.submissionState = .loading
                return .run { send in
                    do {
                        try await credentialsManager.addCredential(credential)
                        try await credentialsManager.registerAccount()
                        await send(.loginSucceeded)
                    } catch is CancellationError {
                        // Cancelled — do not report a failure
                    } catch let error as CredentialsClientError {
                        switch error {
                        case .daemonNotConnected:
                            await send(.loginFailed(.daemonOffline))
                        }
                    } catch {
                        await send(.loginFailed(.invalidCredential))
                    }
                }
                .cancellable(id: CancelID.login, cancelInFlight: true)
            case .loginFailed:
                state.submissionState = .failed
                return .none
            case .loginSucceeded:
                state.submissionState = .idle
                return .none
            }
        }
    }
}
