import ComposableArchitecture

@Reducer
public enum HomeDrawerContent {
    case login(LoginFeature)
    case oneClick(OneClickFeature)
}
