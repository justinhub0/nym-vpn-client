import ComposableArchitecture
import PassphraseSignInFeature

@Reducer
public struct SignInFeature {
    @ObservableState
    public struct State {
        @Presents var destination: SignInDestination.State?

        public init() {}
    }

    public enum Action {
        case backButtonTapped
        case destination(PresentationAction<SignInDestination.Action>)
        case loginUsingSocialsButtonTapped
        case loginWith24WordsButtonTapped
    }

    @Dependency(\.dismiss)
    var dismiss

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .backButtonTapped:
                return .run { _ in await dismiss() }
            case .destination:
                return .none
            case .loginUsingSocialsButtonTapped:
                return .none
            case .loginWith24WordsButtonTapped:
                state.destination = .passphraseSignIn(PassphraseSignInFeature.State())
                return .none
            }
        }
        .ifLet(\.$destination, action: \.destination)
    }
}
