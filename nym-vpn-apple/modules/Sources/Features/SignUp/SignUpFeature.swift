import ComposableArchitecture

@Reducer
public struct SignUpFeature {
    @ObservableState
    public struct State: Equatable {
        public init() {}
    }

    public enum Action {
        case anonymousAccountButtonTapped
        case backButtonTapped
        case signUpWithSocialsButtonTapped
    }

    @Dependency(\.dismiss)
    var dismiss

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { _, action in
            switch action {
            case .anonymousAccountButtonTapped,
                 .signUpWithSocialsButtonTapped:
                return .none
            case .backButtonTapped:
                return .run { _ in await dismiss() }
            }
        }
    }
}
