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
    private let renderSize: CGFloat?
    private let layoutSize: CGFloat?
    private let accessibilityLabel: String
    private let accessibilityHint: String?
    private let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    // MARK: Init

    public init(
        imageName: String,
        imageSize: CGFloat,
        renderSize: CGFloat? = nil,
        layoutSize: CGFloat? = nil,
        accessibilityLabel: String,
        accessibilityHint: String? = nil,
        action: @escaping () -> Void
    ) {
        self.imageName = imageName
        self.systemImageName = nil
        self.imageSize = imageSize
        self.renderSize = renderSize
        self.layoutSize = layoutSize
        self.accessibilityLabel = accessibilityLabel
        self.accessibilityHint = accessibilityHint
        self.action = action
    }

    public init(
        systemImageName: String,
        imageSize: CGFloat,
        renderSize: CGFloat? = nil,
        layoutSize: CGFloat? = nil,
        accessibilityLabel: String,
        accessibilityHint: String? = nil,
        action: @escaping () -> Void
    ) {
        self.imageName = nil
        self.systemImageName = systemImageName
        self.imageSize = imageSize
        self.renderSize = renderSize
        self.layoutSize = layoutSize
        self.accessibilityLabel = accessibilityLabel
        self.accessibilityHint = accessibilityHint
        self.action = action
    }

    // MARK: Body

    public var body: some View {
        Button(action: action) {
            image
                .frame(width: renderSize ?? imageSize, height: renderSize ?? imageSize)
                .frame(width: imageSize, height: imageSize)
                .background(hoverCircle)
                .frame(
                    minWidth: AccessibilityConstants.MinTapTarget.size,
                    minHeight: layoutSize ?? AccessibilityConstants.MinTapTarget.size
                )
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle().inset(by: tapTargetInset))
        .onHover { isHovered = $0 }
        .accessibilityLabel(Text(verbatim: accessibilityLabel))
        .accessibilityHintIfPresent(accessibilityHint)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Helpers

    /// Negative inset that expands the content shape to the full 44-pt tap target when
    /// a reduced `layoutSize` is in use; zero otherwise.
    private var tapTargetInset: CGFloat {
        guard let layoutSize, layoutSize < AccessibilityConstants.MinTapTarget.size else {
            return 0
        }
        return -((AccessibilityConstants.MinTapTarget.size - layoutSize) / 2)
    }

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
                .padding(-Constants.HoverCircle.expansion)
        }
    }

    private var hoverColor: Color {
        colorScheme == .dark ? Color.Nym.white8 : Color.Nym.backgroundHover.opacity(0.15)
    }

    private enum Constants {
        enum HoverCircle {
            static let expansion: CGFloat = 4
        }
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
