import ComposableArchitecture
import LoginFeature
import OneClickFeature

@Reducer
public struct HomeFeature {
    @ObservableState
    public struct State {
        var drawerContent: HomeDrawerContent.State = .login(LoginFeature.State())
        var pendingDrawerContent: HomeDrawerContent.State? = nil
    }

    public enum Action {
        case drawerContent(HomeDrawerContent.Action)
        case drawerLoginButtonTapped
        case drawerOneClickButtonTapped
        case drawerTransitionCompleted
        case leadingButtonTapped
        case trailingButtonTapped
    }

    public var body: some ReducerOf<Self> {
        Scope(state: \.drawerContent, action: \.drawerContent) {
            HomeDrawerContent.body
        }
        Reduce { state, action in
            switch action {
            case .drawerContent:
                return .none
            case .drawerLoginButtonTapped:
                state.pendingDrawerContent = .login(LoginFeature.State())
                return .none
            case .drawerOneClickButtonTapped:
                state.pendingDrawerContent = .oneClick(OneClickFeature.State())
                return .none
            case .drawerTransitionCompleted:
                if let pending = state.pendingDrawerContent {
                    state.drawerContent = pending
                    state.pendingDrawerContent = nil
                }
                return .none
            case .leadingButtonTapped:
                return .none
            case .trailingButtonTapped:
                return .none
            }
        }
    }
}
