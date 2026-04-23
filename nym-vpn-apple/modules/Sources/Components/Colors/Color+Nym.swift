import SwiftUI

public extension Color {
    // MARK: - Nym Design System Colors

    enum Nym {
        // MARK: Brand
        /// Spring Green — primary action / accent (#5BF0A0)
        public static let primary = Color(hex: 0x5BF0A0)
        /// Primary hover state (#4AD88C)
        public static let primaryHover = Color(hex: 0x4AD88C)
        /// Primary dark — gradient endpoint (#076B3E)
        public static let primaryDark = Color(hex: 0x076B3E)

        // MARK: Backgrounds
        /// Deepest background — Aztec (#0A1412)
        public static let backgroundDeep = Color(hex: 0x0A1412)
        /// Default background — Woodsmoke (#111116)
        public static let background = Color(hex: 0x111116)
        /// Elevated surface — Shark (#191920)
        public static let backgroundElevated = Color(hex: 0x191920)
        /// Hover/pressed surface (#22202A)
        public static let backgroundHover = Color(hex: 0x22202A)
        /// Card / inset surface — Baltic Sea (#222028)
        public static let backgroundCard = Color(hex: 0x222028)

        // MARK: Text
        /// Primary text on dark backgrounds (#FFFFFF)
        public static let textPrimary = Color(hex: 0xFFFFFF)
        /// Secondary text (#AEACB1)
        public static let textSecondary = Color(hex: 0xAEACB1)
        /// Tertiary text (#8B8B90)
        public static let textTertiary = Color(hex: 0x8B8B90)
        /// Disabled text (#6C6C6F)
        public static let textDisabled = Color(hex: 0x6C6C6F)

        // MARK: Semantic
        /// Error (#E73E14)
        public static let error = Color(hex: 0xE73E14)
        /// Warning (#FFB400)
        public static let warning = Color(hex: 0xFFB400)
        /// Success (#28C96C)
        public static let success = Color(hex: 0x28C96C)
        /// Info (#485ECA)
        public static let info = Color(hex: 0x485ECA)

        // MARK: UI Chrome
        /// Divider / separator line (#3A3A3C)
        public static let divider = Color(hex: 0x3A3A3C)
        /// Icon default (#5F6368)
        public static let icon = Color(hex: 0x5F6368)
        /// Pure black (#000000)
        public static let black = Color(hex: 0x000000)
        /// Pure white (#FFFFFF)
        public static let white = Color(hex: 0xFFFFFF)

        // MARK: Transparent overlays
        /// White 6% overlay — ring stroke
        public static let white6 = Color(white: 1, opacity: 0.06)
        /// White 8% overlay
        public static let white8 = Color(white: 1, opacity: 0.08)
        /// Primary 8% overlay — subtle tint
        public static let primary8 = Color(hex: 0x5BF0A0).opacity(0.08)
        /// Primary 10% overlay
        public static let primary10 = Color(hex: 0x5BF0A0).opacity(0.10)
        /// Primary 22% overlay
        public static let primary22 = Color(hex: 0x5BF0A0).opacity(0.22)
        /// Primary 40% overlay
        public static let primary40 = Color(hex: 0x5BF0A0).opacity(0.40)
    }
}

// MARK: - Hex initialiser (private to this module)

private extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(red: r, green: g, blue: b, opacity: opacity)
    }
}
