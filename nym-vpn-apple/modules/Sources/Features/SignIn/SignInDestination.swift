import ComposableArchitecture
import PassphraseSignInFeature

@Reducer
public enum SignInDestination {
    case passphraseSignIn(PassphraseSignInFeature)
}
