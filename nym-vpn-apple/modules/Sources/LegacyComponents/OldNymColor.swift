import Components
import SwiftUI

/// Color aliases mapping the legacy `Theme.NymColor` palette used by the
/// ported visual primitives onto the modern `Color.Nym.*` design system.
///
/// These exist solely so that the ported `OldStepView`,
/// `OldWaveDotsView` and `OldSwitchingTitlesView` can be lifted with
/// minimal modification.
public enum OldNymColor {
    public static let background       = Color.Nym.background
    public static let elevation        = Color.Nym.backgroundElevated
    public static let accent           = Color.Nym.primary
    public static let action           = Color.Nym.primary
    public static let primaryText      = Color.Nym.textPrimary
    public static let secondaryText    = Color.Nym.gray1
}
