import ComposableArchitecture
import OneClickFeature
import WelcomeFeature

@Reducer
public struct AppFeature {
    @ObservableState
    public struct State {
        var drawerContent: AppDrawerContent.State = .welcome(WelcomeFeature.State())
        var pendingDrawerContent: AppDrawerContent.State? = nil
    }

    public enum Action {
        case drawerContent(AppDrawerContent.Action)
        case drawerWelcomeButtonTapped
        case drawerOneClickButtonTapped
        case drawerTransitionCompleted
        case leadingButtonTapped
        case trailingButtonTapped
    }

    public var body: some ReducerOf<Self> {
        Scope(state: \.drawerContent, action: \.drawerContent) {
            AppDrawerContent.body
        }
        Reduce { state, action in
            switch action {
            case .drawerContent(.welcome(.destination(.presented(.signIn(.destination(.presented(.passphraseSignIn(.loginButtonTapped)))))))):
                state.pendingDrawerContent = .oneClick(OneClickFeature.State())
                return .none
            case .drawerContent:
                return .none
            case .drawerWelcomeButtonTapped:
                state.pendingDrawerContent = .welcome(WelcomeFeature.State())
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
                state.pendingDrawerContent = .welcome(WelcomeFeature.State())
                return .none
            }
        }
    }
}
