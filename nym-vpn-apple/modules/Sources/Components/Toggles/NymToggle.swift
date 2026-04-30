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

    private let label: String
    private let subtitle: String?
    private let systemImage: String?
    @Binding private var isOn: Bool

    // MARK: Init

    public init(
        _ label: String,
        isOn: Binding<Bool>,
        subtitle: String? = nil,
        systemImage: String? = nil,
    ) {
        self.label = label
        self.subtitle = subtitle
        self.systemImage = systemImage
        _isOn = isOn
    }

    // MARK: Body

    public var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: NymSpacing.sm) {
                if let systemImage {
                    GenericImage(systemImageName: systemImage)
                        .foregroundStyle(Color.Nym.textSecondary)
                        .frame(width: 20, height: 20)
                }
                VStack(alignment: .leading, spacing: NymSpacing.xxs) {
                    Text(verbatim: label)
                        .nymTextStyle(.titleSmall)
                        .foregroundStyle(Color.Nym.textPrimary)

                    if let subtitle {
                        Text(verbatim: subtitle)
                            .nymTextStyle(.bodySmall)
                            .foregroundStyle(Color.Nym.textSecondary)
                    }
                }
                Spacer()
            }
        }
        .toggleStyle(.switch)
        .tint(Color.Nym.primary)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Use the title as the VoiceOver label and, when present, the subtitle
        // as the hint — read after the toggle state ("Kill Switch, switch, off.
        // Disconnect if the internet drops."). Without this explicit override
        // SwiftUI composes both texts into one label, which means the hint
        // information would appear before the state announcement.
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityHintIfPresent(subtitle)
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    VStack(spacing: 0) {
        NymToggle(
            "Kill Switch",
            isOn: .constant(true),
            subtitle: "Disconnect if the internet drops"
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
