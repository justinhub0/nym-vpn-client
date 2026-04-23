import SwiftUI

// MARK: - Text Style

/// A bundled text style pairing a `Font.Nym` preset with its matching
/// letter-spacing and line-spacing values from the Nym design system.
public struct NymTextStyle {
    public let font: Font
    public let tracking: CGFloat
    public let lineSpacing: CGFloat

    public init(font: Font, tracking: CGFloat = 0, lineSpacing: CGFloat = 0) {
        self.font = font
        self.tracking = tracking
        self.lineSpacing = lineSpacing
    }
}

// MARK: - Presets

public extension NymTextStyle {
    /// 18 pt Medium, tracking -1
    static let titleScreen   = NymTextStyle(font: .Nym.titleScreen, tracking: -1)
    /// 16 pt Medium, tracking 1
    static let titleSection  = NymTextStyle(font: .Nym.titleSection, tracking: 1)
    /// 14 pt Medium, tracking 1
    static let titleSmall    = NymTextStyle(font: .Nym.titleSmall, tracking: 1)
    /// 16 pt Regular, tracking -0.5, line spacing 4
    static let bodyLarge     = NymTextStyle(font: .Nym.bodyLarge, tracking: -0.5, lineSpacing: 4)
    /// 14 pt Regular, tracking 1, line spacing 2
    static let bodyDefault   = NymTextStyle(font: .Nym.bodyDefault, tracking: 1, lineSpacing: 2)
    /// 14 pt Bold, tracking 0.5
    static let bodyDefaultBold = NymTextStyle(font: .Nym.bodyDefaultBold, tracking: 0.5)
    /// 12 pt Regular, tracking 1.5, line spacing 2
    static let bodySmall     = NymTextStyle(font: .Nym.bodySmall, tracking: 1.5, lineSpacing: 2)
    /// 12 pt Bold, tracking 0.5
    static let bodySmallBold = NymTextStyle(font: .Nym.bodySmallBold, tracking: 0.5)
    /// 12 pt Regular, tracking 2 — subheading / wide caps label
    static let subheading    = NymTextStyle(font: .Nym.subheading, tracking: 2)
}

// MARK: - ViewModifier

struct NymTextStyleModifier: ViewModifier {
    let style: NymTextStyle

    func body(content: Content) -> some View {
        content
            .font(style.font)
            .tracking(style.tracking)
            .lineSpacing(style.lineSpacing)
    }
}

// MARK: - View helper

public extension View {
    /// Applies a Nym design-system text style (font, tracking, line spacing).
    func nymTextStyle(_ style: NymTextStyle) -> some View {
        modifier(NymTextStyleModifier(style: style))
    }
}
