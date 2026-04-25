import ComposableArchitecture
import LoginFeature
import OneClickFeature

@Reducer
public enum HomeDrawerContent {
    case login(LoginFeature)
    case oneClick(OneClickFeature)
}
