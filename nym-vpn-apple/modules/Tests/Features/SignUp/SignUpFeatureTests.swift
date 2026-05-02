import ComposableArchitecture
import Constants
import Foundation
import GeneratePassphraseFeature
import PassphraseSignInFeature
import Testing

@testable import SignUpFeature

@MainActor
@Suite("SignUpFeature")
struct SignUpFeatureTests {
    #if os(iOS)
    @Test("anonymousAccountButtonTapped on iOS presents the GeneratePassphrase flow")
    func anonymousButtonOnIOS() async {
        let openedURLs = LockIsolated<[URL]>([])

        let store = withDependencies {
            $0.externalLinkClient.openExternal = { url in
                openedURLs.withValue { $0.append(url) }
            }
        } operation: {
            TestStore(initialState: SignUpFeature.State()) {
                SignUpFeature()
            }
        }

        await store.send(.anonymousAccountButtonTapped) {
            $0.destination = .generatePassphrase(GeneratePassphraseFeature.State())
        }

        #expect(openedURLs.value.isEmpty)
    }
    #endif

    #if os(macOS)
    @Test("anonymousAccountButtonTapped on macOS opens pricing URL and presents PassphraseSignIn")
    func anonymousButtonOnMacOS() async {
        let openedURLs = LockIsolated<[URL]>([])

        let store = withDependencies {
            $0.externalLinkClient.openExternal = { url in
                openedURLs.withValue { $0.append(url) }
            }
        } operation: {
            TestStore(initialState: SignUpFeature.State()) {
                SignUpFeature()
            }
        }

        await store.send(.anonymousAccountButtonTapped) {
            $0.destination = .passphraseSignIn(PassphraseSignInFeature.State())
        }

        #expect(openedURLs.value == [URL(string: Constants.pricingURL.rawValue)!])
    }
    #endif
}
