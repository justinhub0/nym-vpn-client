import ComposableArchitecture
import SignInFeature
import SignUpFeature

@Reducer
public struct WelcomeFeature {
    @ObservableState
    public struct State {
        @Presents public var destination: WelcomeDestination.State?

        public init() {}
    }

    public enum Action {
        case destination(PresentationAction<WelcomeDestination.Action>)
        case signInButtonTapped
        case signUpButtonTapped
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .destination:
                return .none
            case .signInButtonTapped:
                state.destination = .signIn(SignInFeature.State())
                return .none
            case .signUpButtonTapped:
                state.destination = .signUp(SignUpFeature.State())
                return .none
            }
        }
        .ifLet(\.$destination, action: \.destination)
    }
}
