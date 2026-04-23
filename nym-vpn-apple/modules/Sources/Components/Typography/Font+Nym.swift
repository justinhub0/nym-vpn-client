import SwiftUI

public extension Font {
    // MARK: - Nym Design System Typography
    //
    // All presets use the Lab Grotesque typeface. The host app must register
    // the font files (via the Theme package or equivalent) before these will
    // render; SwiftUI falls back to the system font silently if the custom
    // font is unavailable.

    enum Nym {
        // MARK: Titles
        // Note: The Nym design system specifies weight 500 (Medium) for titles.
        // The project currently only bundles Regular (400) and Bold (700) LabGrotesque
        // faces. Bold is used here as the closest available weight for titles.
        // Add LabGrotesque-Medium.ttf to the font resources to achieve the exact spec.

        /// 18 pt Bold — primary screen title. Scales with Dynamic Type relative to `.title3`.
        public static let titleScreen = Font.custom("LabGrotesque-Bold", size: 18, relativeTo: .title3)
        /// 16 pt Bold — card / section heading. Scales relative to `.headline`.
        public static let titleSection = Font.custom("LabGrotesque-Bold", size: 16, relativeTo: .headline)
        /// 14 pt Bold — small title / row heading. Scales relative to `.subheadline`.
        public static let titleSmall = Font.custom("LabGrotesque-Bold", size: 14, relativeTo: .subheadline)

        // MARK: Body

        /// 16 pt Regular — large body copy. Scales relative to `.body`.
        public static let bodyLarge = Font.custom("LabGrotesque-Regular", size: 16, relativeTo: .body)
        /// 14 pt Regular — default body copy. Scales relative to `.callout`.
        public static let bodyDefault = Font.custom("LabGrotesque-Regular", size: 14, relativeTo: .callout)
        /// 14 pt Bold — emphasised body copy. Scales relative to `.callout`.
        public static let bodyDefaultBold = Font.custom("LabGrotesque-Bold", size: 14, relativeTo: .callout)
        /// 12 pt Regular — small / caption copy. Scales relative to `.caption`.
        public static let bodySmall = Font.custom("LabGrotesque-Regular", size: 12, relativeTo: .caption)
        /// 12 pt Bold — emphasised caption. Scales relative to `.caption`.
        public static let bodySmallBold = Font.custom("LabGrotesque-Bold", size: 12, relativeTo: .caption)

        // MARK: Subheading / Label

        /// 12 pt Regular, wide tracking — VPN subheading / all-caps label. Scales relative to `.caption`.
        public static let subheading = Font.custom("LabGrotesque-Regular", size: 12, relativeTo: .caption)
    }
}
