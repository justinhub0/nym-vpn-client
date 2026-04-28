import ComposableArchitecture
import OneClickFeature
import WelcomeFeature

@Reducer
public enum AppDrawerContent {
    case oneClick(OneClickFeature)
    case welcome(WelcomeFeature)
}
