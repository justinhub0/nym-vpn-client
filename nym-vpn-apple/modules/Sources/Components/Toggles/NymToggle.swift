import SwiftUI

// MARK: - NymToggle

/// A settings-row toggle following the Nym design system: a leading label
/// (with optional subtitle) and a trailing system `Toggle` tinted with the
/// Nym primary colour.
///
/// ```swift
/// @State var isOn = false
///
/// NymToggle("Kill Switch", subtitle: "Disconnect if the internet drops", isOn: $isOn)
/// ```
public struct NymToggle: View {
    // MARK: Properties

    private let label: LocalizedStringKey
    private let subtitle: LocalizedStringKey?
    @Binding private var isOn: Bool

    // MARK: Init

    public init(
        _ label: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil,
        isOn: Binding<Bool>
    ) {
        self.label = label
        self.subtitle = subtitle
        _isOn = isOn
    }

    // MARK: Body

    public var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: NymSpacing.xxs) {
                Text(label)
                    .nymTextStyle(.titleSmall)
                    .foregroundStyle(Color.Nym.textPrimary)

                if let subtitle {
                    Text(subtitle)
                        .nymTextStyle(.bodySmall)
                        .foregroundStyle(Color.Nym.textSecondary)
                }
            }
        }
        .toggleStyle(.switch)
        .tint(Color.Nym.primary)
        // Use the title as the VoiceOver label and, when present, the subtitle
        // as the hint — read after the toggle state ("Kill Switch, switch, off.
        // Disconnect if the internet drops."). Without this explicit override
        // SwiftUI composes both texts into one label, which means the hint
        // information would appear before the state announcement.
        .accessibilityLabel(Text(label))
        .accessibilityHintIfPresent(subtitle)
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    VStack(spacing: 0) {
        NymToggle(
            "Kill Switch",
            subtitle: "Disconnect if the internet drops",
            isOn: .constant(true)
        )
        .padding(.horizontal, NymSpacing.component)
        .frame(height: 72)

        NymDivider()
            .padding(.leading, NymSpacing.component)

        NymToggle("IPv6 support", isOn: .constant(false))
            .padding(.horizontal, NymSpacing.component)
            .frame(height: 72)
    }
    .background(Color.Nym.backgroundCard)
    .clipShape(RoundedRectangle(cornerRadius: 12))
    .padding(NymSpacing.section)
    .background(Color.Nym.background)
}
#endif
