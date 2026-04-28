import ComposableArchitecture
import SignInFeature
import SignUpFeature

@Reducer
public enum WelcomeDestination {
    case signIn(SignInFeature)
    case signUp(SignUpFeature)
}
