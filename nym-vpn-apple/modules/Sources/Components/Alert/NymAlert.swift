import SwiftUI

// MARK: - Model

public extension NymAlert {
    /// The visual style of an alert, which controls the icon and accent colour.
    enum Style: Equatable {
        case warning
        case info
        case error
        case success
    }

    /// The data needed to display a single alert instance.
    struct Item: Equatable, Identifiable {
        public let id: UUID
        public var style: Style
        public var title: String
        public var message: String?
        public var cancelTitle: String
        public var confirmTitle: String

        public init(
            id: UUID = UUID(),
            style: Style,
            title: String,
            message: String? = nil,
            cancelTitle: String,
            confirmTitle: String
        ) {
            self.id = id
            self.style = style
            self.title = title
            self.message = message
            self.cancelTitle = cancelTitle
            self.confirmTitle = confirmTitle
        }
    }
}

// MARK: - View

/// A modal confirmation dialog with a dimmed overlay.
///
/// `NymAlert` is a low-level view you can embed directly. For overlay
/// presentation use the `View.nymAlert(item:onCancel:onConfirm:)` modifier
/// instead.
public struct NymAlert: View {
    let item: Item
    let onCancel: () -> Void
    let onConfirm: () -> Void

    public init(
        item: Item,
        onCancel: @escaping () -> Void,
        onConfirm: @escaping () -> Void
    ) {
        self.item = item
        self.onCancel = onCancel
        self.onConfirm = onConfirm
    }

    public var body: some View {
        VStack(spacing: NymSpacing.component) {
            iconView
            textSection
            buttonRow
        }
        .padding(NymSpacing.component)
        .background(Color.Nym.alertSurface)
        .clipShape(RoundedRectangle(cornerRadius: Constants.cornerRadius, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 16, x: 0, y: 4)
        .padding(.horizontal, NymSpacing.component)
    }

    private var iconView: some View {
        Image(systemName: item.style.systemImageName)
            .resizable()
            .scaledToFit()
            .frame(width: Constants.Icon.size, height: Constants.Icon.size)
            .foregroundStyle(item.style.iconColor)
    }

    private var textSection: some View {
        VStack(spacing: NymSpacing.xs) {
            Text(verbatim: item.title)
                .nymTextStyle(.titleSmall)
                .foregroundStyle(Color.Nym.alertPrimaryText)
                .multilineTextAlignment(.center)
            if let message = item.message {
                Text(verbatim: message)
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.alertSecondaryText)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var buttonRow: some View {
        HStack(spacing: NymSpacing.sm) {
            cancelButton
            confirmButton
        }
    }

    private var cancelButton: some View {
        Button(action: onCancel) {
            Text(verbatim: item.cancelTitle)
                .nymTextStyle(.bodySmallBold)
                .foregroundStyle(Color.Nym.alertSecondaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, NymSpacing.sm)
                .overlay(
                    Capsule()
                        .strokeBorder(Color.Nym.alertSecondaryText, lineWidth: Constants.Button.borderWidth)
                )
        }
        .buttonStyle(.plain)
    }

    private var confirmButton: some View {
        Button(action: onConfirm) {
            Text(verbatim: item.confirmTitle)
                .nymTextStyle(.bodySmallBold)
                .foregroundStyle(Color.Nym.snackbarText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, NymSpacing.sm)
                .background(Color.Nym.primary, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private enum Constants {
        static let cornerRadius: CGFloat = 12

        enum Icon {
            static let size: CGFloat = 40
        }

        enum Button {
            static let borderWidth: CGFloat = 1.5
        }
    }
}

// MARK: - Style helpers

private extension NymAlert.Style {
    var systemImageName: String {
        switch self {
        case .warning: "exclamationmark.triangle.fill"
        case .info:    "info.circle.fill"
        case .error:   "xmark.circle.fill"
        case .success: "checkmark.circle.fill"
        }
    }

    var iconColor: Color {
        switch self {
        case .warning: Color.Nym.warning
        case .info:    Color.Nym.info
        case .error:   Color.Nym.error
        case .success: Color.Nym.success
        }
    }
}

// MARK: - View modifier (plain SwiftUI)

extension View {
    /// Presents a `NymAlert` as a full-overlay modal.
    ///
    /// - Parameters:
    ///   - item: Binding to the currently displayed item. Set to `nil` to dismiss.
    ///   - onCancel: Called when the user taps the cancel button.
    ///   - onConfirm: Called when the user taps the confirm button.
    public func nymAlert(
        item: Binding<NymAlert.Item?>,
        onCancel: (() -> Void)? = nil,
        onConfirm: (() -> Void)? = nil
    ) -> some View {
        modifier(NymAlertModifier(item: item, onCancel: onCancel, onConfirm: onConfirm))
    }
}

// MARK: - Presentation modifier

private struct NymAlertModifier: ViewModifier {
    @Binding var item: NymAlert.Item?
    let onCancel: (() -> Void)?
    let onConfirm: (() -> Void)?

    func body(content: Content) -> some View {
        content.overlay {
            if let currentItem = item {
                ZStack {
                    Color.black.opacity(0.5)
                        .ignoresSafeArea()
                    NymAlert(
                        item: currentItem,
                        onCancel: {
                            onCancel?()
                            item = nil
                        },
                        onConfirm: {
                            onConfirm?()
                            item = nil
                        }
                    )
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: item?.id)
    }
}

// MARK: - Previews

#Preview("Warning") {
    ZStack {
        Color.Nym.background.ignoresSafeArea()
        NymAlert(
            item: .init(
                style: .warning,
                title: "Log out of this device?",
                message: "You'll need your 24-word passphrase to sign in again.",
                cancelTitle: "Cancel",
                confirmTitle: "Logout"
            ),
            onCancel: {},
            onConfirm: {}
        )
    }
    .preferredColorScheme(.dark)
}

#Preview("Warning (Light)") {
    ZStack {
        Color.gray.opacity(0.1).ignoresSafeArea()
        NymAlert(
            item: .init(
                style: .warning,
                title: "Log out of this device?",
                message: "You'll need your 24-word passphrase to sign in again.",
                cancelTitle: "Cancel",
                confirmTitle: "Logout"
            ),
            onCancel: {},
            onConfirm: {}
        )
    }
    .preferredColorScheme(.light)
}
