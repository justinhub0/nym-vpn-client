import SwiftUI

// MARK: - Model

public extension NymSnackbar {
    /// The visual style of a snackbar, which controls the icon, accent colour, and background.
    enum Style: Equatable {
        /// Positive confirmation — green check-circle icon, light surface.
        case confirmation
        /// Neutral information — dark info icon, light surface.
        case neutral
        /// Non-critical advisory — yellow warning icon, light surface.
        case warning
        /// Error or failure — red cancel icon, light surface.
        case negative
        /// Critical alert requiring immediate action — red background, white content.
        case critical
    }

    /// The data needed to display a single snackbar instance.
    struct Item: Equatable, Identifiable {
        public let id: UUID
        public var style: Style
        public var title: String
        public var message: String?
        /// When non-nil a pill action button is shown at the bottom-trailing corner.
        public var actionTitle: String?

        public init(
            id: UUID = UUID(),
            style: Style,
            title: String,
            message: String? = nil,
            actionTitle: String? = nil
        ) {
            self.id = id
            self.style = style
            self.title = title
            self.message = message
            self.actionTitle = actionTitle
        }
    }
}

// MARK: - View

/// A floating notification banner that slides up from the bottom of the screen.
///
/// `NymSnackbar` is a low-level view you can embed directly. For overlay
/// presentation use the `View.nymSnackbar(item:autoDismissAfter:onAction:)`
/// modifier instead.
public struct NymSnackbar: View {
    let item: Item
    /// Called when the user taps the action button. `nil` hides the button.
    let onAction: (() -> Void)?
    /// Called when the user taps the close button. `nil` hides the button.
    let onDismiss: (() -> Void)?

    public init(item: Item, onAction: (() -> Void)? = nil, onDismiss: (() -> Void)? = nil) {
        self.item = item
        self.onAction = onAction
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(alignment: .trailing, spacing: NymSpacing.sm) {
            HStack(alignment: .top, spacing: NymSpacing.lg) {
                iconView
                textColumn
                if onDismiss != nil {
                    closeButton
                }
            }
            if let actionTitle = item.actionTitle, onAction != nil {
                actionButton(title: actionTitle)
            }
        }
        .padding(NymSpacing.lg)
        .background(
            item.style.backgroundColor,
            in: RoundedRectangle(cornerRadius: Constants.cornerRadius, style: .continuous)
        )
        .shadow(
            color: Color.black.opacity(Constants.Shadow.innerOpacity),
            radius: Constants.Shadow.innerRadius,
            x: 0,
            y: Constants.Shadow.innerY
        )
        .shadow(
            color: Color.black.opacity(Constants.Shadow.outerOpacity),
            radius: Constants.Shadow.outerRadius,
            x: 0,
            y: Constants.Shadow.outerY
        )
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }

    // MARK: - Sub-views

    @ViewBuilder private var iconView: some View {
        Image(systemName: item.style.systemImageName)
            .resizable()
            .scaledToFit()
            .frame(width: Constants.Icon.size, height: Constants.Icon.size)
            .foregroundStyle(item.style.iconColor)
            .accessibilityHidden(true)
    }

    private var textColumn: some View {
        VStack(alignment: .leading, spacing: NymSpacing.xxs) {
            Text(item.title)
                .nymTextStyle(.titleSmall)
                .foregroundStyle(item.style.contentColor)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let message = item.message {
                Text(message)
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(item.style.contentColor.opacity(0.7))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var closeButton: some View {
        Button {
            onDismiss?()
        } label: {
            Image(systemName: "xmark")
                .resizable()
                .scaledToFit()
                .frame(width: Constants.CloseButton.imageSize, height: Constants.CloseButton.imageSize)
                .foregroundStyle(item.style.contentColor.opacity(0.6))
                .frame(width: Constants.CloseButton.frameSize, height: Constants.CloseButton.frameSize)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("snackbar.dismiss".localizedString))
    }

    private func actionButton(title: String) -> some View {
        Button {
            onAction?()
        } label: {
            Text(title)
                .nymTextStyle(.bodySmallBold)
                .foregroundStyle(item.style.contentColor)
                .padding(.horizontal, NymSpacing.md)
                .padding(.vertical, NymSpacing.sm)
                .overlay(
                    Capsule()
                        .strokeBorder(item.style.contentColor, lineWidth: Constants.ActionButton.borderWidth)
                )
        }
        .buttonStyle(.plain)
    }
    private enum Constants {
        static let cornerRadius: CGFloat = 12

        enum Icon {
            static let size: CGFloat = 24
        }

        enum CloseButton {
            static let imageSize: CGFloat = 14
            static let frameSize: CGFloat = 24
        }

        enum ActionButton {
            static let borderWidth: CGFloat = 1.5
        }

        enum Shadow {
            static let innerRadius: CGFloat = 2
            static let innerY: CGFloat = 1
            static let innerOpacity: Double = 0.30
            static let outerRadius: CGFloat = 6
            static let outerY: CGFloat = 2
            static let outerOpacity: Double = 0.15
        }
    }
}

// MARK: - Style helpers (private)

private extension NymSnackbar.Style {
    var systemImageName: String {
        switch self {
        case .confirmation:
            "checkmark.circle.fill"
        case .neutral:
            "info.circle.fill"
        case .warning:
            "exclamationmark.triangle.fill"
        case .negative:
            "xmark.circle.fill"
        case .critical:
            "exclamationmark.circle.fill"
        }
    }

    var backgroundColor: Color {
        switch self {
        case .critical:
            Color.Nym.snackbarCritical
        default:
            Color.Nym.snackbarSurface
        }
    }

    var contentColor: Color {
        switch self {
        case .critical:
            .white
        default:
            Color.Nym.snackbarText
        }
    }

    var iconColor: Color {
        switch self {
        case .confirmation:
            Color.Nym.success
        case .neutral:
            Color.Nym.snackbarText
        case .warning:
            Color.Nym.warning
        case .negative:
            Color.Nym.error
        case .critical:
            .white
        }
    }
}

// MARK: - View modifier (plain SwiftUI)

extension View {
    /// Overlays a `NymSnackbar` anchored to the top or bottom of this view.
    ///
    /// ```swift
    /// ContentView()
    ///     .nymSnackbar(item: $snackbarItem) { item in
    ///         handleAction(item)
    ///     }
    /// ```
    ///
    /// - Parameters:
    ///   - item: Binding to the currently displayed item. Set to `nil` to dismiss.
    ///   - alignment: Whether the snackbar appears at the `.top` or `.bottom` of the view. Defaults to `.top`.
    ///   - autoDismissAfter: Seconds before the snackbar automatically dismisses
    ///     itself. Pass `nil` to disable auto-dismiss. Defaults to `4`.
    ///   - onAction: Called when the user taps the action button.
    public func nymSnackbar(
        item: Binding<NymSnackbar.Item?>,
        alignment: VerticalEdge = .top,
        autoDismissAfter interval: TimeInterval? = 4,
        onAction: ((NymSnackbar.Item) -> Void)? = nil
    ) -> some View {
        modifier(NymSnackbarModifier(item: item, alignment: alignment, autoDismissAfter: interval, onAction: onAction))
    }
}

// MARK: - Presentation modifier

private struct NymSnackbarModifier: ViewModifier {
    @Binding var item: NymSnackbar.Item?
    let alignment: VerticalEdge
    let autoDismissAfter: TimeInterval?
    let onAction: ((NymSnackbar.Item) -> Void)?

    func body(content: Content) -> some View {
        let overlayAlignment: Alignment = alignment == .top ? .top : .bottom
        let transitionEdge: Edge = alignment == .top ? .top : .bottom
        content.overlay(alignment: overlayAlignment) {
            if let currentItem = item {
                NymSnackbar(
                    item: currentItem,
                    onAction: {
                        onAction?(currentItem)
                        item = nil
                    },
                    onDismiss: { item = nil }
                )
                .padding(.horizontal, NymSpacing.lg)
                .padding(alignment == .top ? .top : .bottom, NymSpacing.lg)
                .transition(.move(edge: transitionEdge).combined(with: .opacity))
                // Auto-dismiss: restart the timer whenever the item identity changes.
                .task(id: currentItem.id) {
                    guard let autoDismissAfter else { return }
                    do {
                        try await Task.sleep(for: .seconds(autoDismissAfter))
                        item = nil
                    } catch {
                        // Task cancelled — dismissed early by user action.
                    }
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: item?.id)
    }
}

// MARK: - Previews

#Preview("All styles") {
    ScrollView {
        VStack(spacing: NymSpacing.lg) {
            ForEach(previewStyles, id: \.label) { entry in
                VStack(alignment: .leading, spacing: NymSpacing.sm) {
                    Text(entry.label)
                        .font(.caption.bold())
                        .foregroundStyle(.white.opacity(0.5))
                        .padding(.leading, NymSpacing.xxs)

                    // Title only
                    NymSnackbar(
                        item: .init(style: entry.style, title: "\(entry.label): title only")
                    )

                    // Title + message
                    NymSnackbar(
                        item: .init(
                            style: entry.style,
                            title: "\(entry.label): with message",
                            message: "Supporting detail text appears here."
                        )
                    )

                    // Title + message + action + dismiss
                    NymSnackbar(
                        item: .init(
                            style: entry.style,
                            title: "\(entry.label): with action",
                            message: "Tap the action to proceed.",
                            actionTitle: "View details"
                        ),
                        onAction: {},
                        onDismiss: {}
                    )
                }
            }
        }
        .padding(NymSpacing.lg)
    }
    .background(Color(red: 0.07, green: 0.07, blue: 0.1))
}

private struct PreviewStyleEntry {
    let label: String
    let style: NymSnackbar.Style
}

private let previewStyles: [PreviewStyleEntry] = [
    PreviewStyleEntry(label: "Confirmation", style: .confirmation),
    PreviewStyleEntry(label: "Neutral", style: .neutral),
    PreviewStyleEntry(label: "Warning", style: .warning),
    PreviewStyleEntry(label: "Negative", style: .negative),
    PreviewStyleEntry(label: "Critical", style: .critical)
]
