import ComposableArchitecture

@Reducer
public struct HomeFeature {

    @ObservableState
    public struct State {
        
    }

    public enum Action {
        case leadingButtonTapped
        case trailingButtonTapped
    }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .leadingButtonTapped:
                return .none
            case .trailingButtonTapped:
                return .none
            }
        }
    }
}
