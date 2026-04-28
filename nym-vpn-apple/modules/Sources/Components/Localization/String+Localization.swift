import Foundation

public extension String {
    var localizedString: String {
        Bundle.module.localizedStringFallback(forKey: self)
    }
}
