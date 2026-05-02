import ComposableArchitecture
import GeneratePassphraseFeature
import PassphraseSignInFeature
import ProcessingAccountFeature

@Reducer
public enum SignUpDestination {
    case generatePassphrase(GeneratePassphraseFeature)
    case passphraseSignIn(PassphraseSignInFeature)
    case processingAccount(ProcessingAccountFeature)
}

extension SignUpDestination.State: Equatable {}
