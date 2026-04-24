import SwiftUI

// MARK: - ImageButton

/// A button that renders a Nym design-system image with a HIG-compliant tap
/// target and, on macOS, a circular hover highlight centred on the image.
///
/// ```swift
/// ImageButton(
///     systemImageName: "gear",
///     imageSize: 36,
///     accessibilityLabel: "Settings"
/// ) {
///     store.send(.trailingButtonTapped)
/// }
/// ```
public struct ImageButton: View {
    // MARK: Properties

    private let imageName: String?
    private let systemImageName: String?
    private let imageSize: CGFloat
    private let accessibilityLabel: LocalizedStringKey
    private let accessibilityHint: LocalizedStringKey?
    private let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    // MARK: Init

    public init(
        imageName: String,
        imageSize: CGFloat,
        accessibilityLabel: LocalizedStringKey,
        accessibilityHint: LocalizedStringKey? = nil,
        action: @escaping () -> Void
    ) {
        self.imageName = imageName
        self.systemImageName = nil
        self.imageSize = imageSize
        self.accessibilityLabel = accessibilityLabel
        self.accessibilityHint = accessibilityHint
        self.action = action
    }

    public init(
        systemImageName: String,
        imageSize: CGFloat,
        accessibilityLabel: LocalizedStringKey,
        accessibilityHint: LocalizedStringKey? = nil,
        action: @escaping () -> Void
    ) {
        self.imageName = nil
        self.systemImageName = systemImageName
        self.imageSize = imageSize
        self.accessibilityLabel = accessibilityLabel
        self.accessibilityHint = accessibilityHint
        self.action = action
    }

    // MARK: Body

    public var body: some View {
        Button(action: action) {
            image
                .frame(width: imageSize, height: imageSize)
                .background(hoverCircle)
                .frame(
                    minWidth: AccessibilityConstants.MinTapTarget.size,
                    minHeight: AccessibilityConstants.MinTapTarget.size
                )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel(Text(accessibilityLabel))
        .accessibilityHintIfPresent(accessibilityHint)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Helpers

    @ViewBuilder
    private var image: some View {
        if let imageName {
            GenericImage(imageName: imageName)
        } else if let systemImageName {
            GenericImage(systemImageName: systemImageName)
        }
    }

    @ViewBuilder
    private var hoverCircle: some View {
        if isHovered {
            Circle()
                .fill(hoverColor)
                .padding(-4)
        }
    }

    private var hoverColor: Color {
        colorScheme == .dark ? Color.Nym.white8 : Color.Nym.backgroundHover.opacity(0.15)
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    VStack(spacing: NymSpacing.l) {
        ImageButton(
            systemImageName: "moon.circle",
            imageSize: 29,
            accessibilityLabel: "Theme"
        ) {}

        ImageButton(
            systemImageName: "gear",
            imageSize: 36,
            accessibilityLabel: "Settings",
            accessibilityHint: "Opens the settings screen"
        ) {}
    }
    .padding(NymSpacing.section)
    .background(Color.Nym.background)
}
#endif
