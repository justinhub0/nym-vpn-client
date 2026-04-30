import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

public extension Color {
    // MARK: - Nym Design System Colors
    //
    // Colors are defined in Colors.xcassets so that light-mode variants can be
    // added later without touching Swift code. Each colorset is named
    // "Nym.<Token>" (e.g. "Nym.Primary").

    enum Nym {
        // MARK: Brand
        /// Spring Green — primary action / accent
        public static let primary      = Color("Nym.Primary", bundle: .module)
        /// Primary hover state
        public static let primaryHover = Color("Nym.PrimaryHover", bundle: .module)
        /// Primary dark — gradient endpoint
        public static let primaryDark  = Color("Nym.PrimaryDark", bundle: .module)

        // MARK: Backgrounds
        /// Deepest background — Aztec
        public static let backgroundDeep     = Color("Nym.BackgroundDeep", bundle: .module)
        /// Default background — Woodsmoke
        public static let background         = Color("Nym.Background", bundle: .module)
        /// Elevated surface — Shark
        public static let backgroundElevated = Color("Nym.BackgroundElevated", bundle: .module)
        /// Hover/pressed surface
        public static let backgroundHover    = Color("Nym.BackgroundHover", bundle: .module)
        /// Card / inset surface — Baltic Sea
        public static let backgroundCard     = Color("Nym.BackgroundCard", bundle: .module)

        // MARK: Text
        /// Primary text on dark backgrounds
        public static let textPrimary   = Color("Nym.TextPrimary", bundle: .module)
        /// Secondary text
        public static let textSecondary = Color("Nym.TextSecondary", bundle: .module)
        /// Tertiary text
        public static let textTertiary  = Color("Nym.TextTertiary", bundle: .module)
        /// Disabled text
        public static let textDisabled  = Color("Nym.TextDisabled", bundle: .module)

        // MARK: Semantic
        /// Error
        public static let error   = Color("Nym.Error", bundle: .module)
        /// Warning
        public static let warning = Color("Nym.Warning", bundle: .module)
        /// Success
        public static let success = Color("Nym.Success", bundle: .module)
        /// Info
        public static let info    = Color("Nym.Info", bundle: .module)

        // MARK: Brand accent colors
        /// Orange — used for "expiring soon" urgency (matches `NymColor.orange` in legacy Theme)
        public static let orange = Color(red: 0.98, green: 0.43, blue: 0.31)

        // MARK: UI Chrome
        /// Divider / separator line
        public static let divider = Color("Nym.Divider", bundle: .module)
        /// Mid-gray — used for subtle icons and inactive carets (#B0ADB6)
        public static let gray1   = Color("Nym.Gray1", bundle: .module)
        /// Darker mid-gray — used for connected button border (#66656A)
        public static let gray2   = Color("Nym.Gray2", bundle: .module)
        /// Very dark near-black gray — anonymous mode thumb in dark (#1D1D1F)
        public static let gray12  = Color("Nym.Gray12", bundle: .module)
        /// Icon default
        public static let icon    = Color("Nym.Icon", bundle: .module)
        /// Pure black
        public static let black   = Color("Nym.Black", bundle: .module)
        /// Pure white
        public static let white   = Color("Nym.White", bundle: .module)

        // MARK: Transparent overlays
        /// White 6% overlay — ring stroke
        public static let white6    = Color("Nym.White6", bundle: .module)
        /// White 8% overlay
        public static let white8    = Color("Nym.White8", bundle: .module)
        /// Primary 8% overlay — subtle tint
        public static let primary8  = Color("Nym.Primary8", bundle: .module)
        /// Primary 10% overlay
        public static let primary10 = Color("Nym.Primary10", bundle: .module)
        /// Primary 22% overlay
        public static let primary22 = Color("Nym.Primary22", bundle: .module)
        /// Primary 40% overlay
        public static let primary40 = Color("Nym.Primary40", bundle: .module)

        // MARK: Alert (system-adaptive — automatically correct in light and dark mode)
        /// Alert card surface — light gray in light mode, dark gray (#2c2c2e) in dark mode.
        public static let alertSurface: Color = {
            #if canImport(UIKit)
            return Color(UIColor.secondarySystemBackground)
            #else
            return Color(NSColor.windowBackgroundColor)
            #endif
        }()

        /// Primary text colour inside an alert — adapts to light/dark mode.
        public static let alertPrimaryText: Color = {
            #if canImport(UIKit)
            return Color(UIColor.label)
            #else
            return Color(NSColor.labelColor)
            #endif
        }()

        /// Secondary text colour inside an alert (e.g. message body).
        public static let alertSecondaryText: Color = {
            #if canImport(UIKit)
            return Color(UIColor.secondaryLabel)
            #else
            return Color(NSColor.secondaryLabelColor)
            #endif
        }()

        // MARK: Snackbar (inverse surface — light on dark app background)
        /// Snackbar card surface — light gray (#EEEEEE)
        public static let snackbarSurface   = Color("Nym.SnackbarSurface", bundle: .module)
        /// Snackbar text — near-black (#1C1B1F)
        public static let snackbarText      = Color("Nym.SnackbarText", bundle: .module)
        /// Critical snackbar background — red (#CD2C3C)
        public static let snackbarCritical  = Color("Nym.SnackbarCritical", bundle: .module)
    }
}
