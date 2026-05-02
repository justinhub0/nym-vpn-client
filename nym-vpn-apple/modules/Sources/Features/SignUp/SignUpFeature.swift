import ComposableArchitecture
import Constants
import ExternalLinkClient
import Foundation
import GeneratePassphraseFeature
import PassphraseSignInFeature

@Reducer
public struct SignUpFeature {
    @ObservableState
    public struct State: Equatable {
        @Presents public var destination: SignUpDestination.State?

        public init() {}
    }

    public enum Action {
        case anonymousAccountButtonTapped
        case backButtonTapped
        case destination(PresentationAction<SignUpDestination.Action>)
        case signUpWithSocialsButtonTapped
    }

    @Dependency(\.dismiss)
    var dismiss
    @Dependency(\.externalLinkClient)
    var externalLinkClient

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .anonymousAccountButtonTapped:
                #if os(iOS)
                state.destination = .generatePassphrase(GeneratePassphraseFeature.State())
                return .none
                #elseif os(macOS)
                state.destination = .passphraseSignIn(PassphraseSignInFeature.State())
                if let url = URL(string: Constants.pricingURL.rawValue) {
                    externalLinkClient.openExternal(url)
                }
                return .none
                #endif
            case .backButtonTapped:
                return .run { _ in await dismiss() }
            case .destination:
                return .none
            case .signUpWithSocialsButtonTapped:
                return .none
            }
        }
        .ifLet(\.$destination, action: \.destination)
    }
}

