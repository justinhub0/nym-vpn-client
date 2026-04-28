import ComposableArchitecture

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
        case loginButtonTapped
    }

    @Dependency(\.dismiss) var dismiss

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { _, action in
            switch action {
            case .backButtonTapped:
                return .run { _ in await dismiss() }
            case .binding:
                return .none
            case .loginButtonTapped:
                return .none
            }
        }
    }
}
