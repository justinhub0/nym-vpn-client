import SwiftUI

// MARK: - Conditional accessibility hint

extension View {
    /// Applies `.accessibilityHint` only when `hint` is non-nil, avoiding the
    /// VoiceOver quirk of announcing an empty hint string.
    @ViewBuilder
    func accessibilityHintIfPresent(_ hint: LocalizedStringKey?) -> some View {
        if let hint {
            accessibilityHint(Text(hint))
        } else {
            self
        }
    }
}
