import ComposableArchitecture

@Reducer
public struct SignInFeature {
    @ObservableState
    public struct State: Equatable {
        public init() {}
    }

    public enum Action {
        case backButtonTapped
        case loginUsingSocialsButtonTapped
        case loginWith24WordsButtonTapped
    }

    @Dependency(\.dismiss) var dismiss

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { _, action in
            switch action {
            case .backButtonTapped:
                return .run { _ in await dismiss() }
            case .loginUsingSocialsButtonTapped,
                 .loginWith24WordsButtonTapped:
                return .none
            }
        }
    }
}
