import SwiftUI

// MARK: - NymDivider

/// A 1-point horizontal separator in the Nym design-system divider colour.
///
/// Drop it directly between list rows or inside a card:
/// ```swift
/// NymDivider()
/// NymDivider(color: .Nym.white6)  // custom tint
/// ```
public struct NymDivider: View {
    private let color: Color

    public init(color: Color = .Nym.divider) {
        self.color = color
    }

    public var body: some View {
        Rectangle()
            .fill(color)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    VStack(spacing: NymSpacing.md) {
        NymDivider()
        NymDivider(color: .Nym.white6)
        NymDivider(color: .Nym.primary)
    }
    .padding(NymSpacing.section)
    .background(Color.Nym.background)
}
#endif
