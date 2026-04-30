import Foundation

/// Returns the localised "plan valid until" / "plan expires on" subtitle string.
///
/// Use this to build a consistent plan-expiry string across features
/// (e.g. `SettingsListFeature` and `AccountAndDevicesFeature`) without
/// duplicating the date-format or prefix logic.
///
/// - Parameters:
///   - date: The date the plan is valid until.
///   - isExpiring: When `true` the "expires on" prefix is used; otherwise "valid until".
/// - Returns: A fully formed, localised subtitle string ready for display.
public func planValidUntilText(date: Date, isExpiring: Bool) -> String {
    let dateString = date.formatted(.dateTime.day().month(.wide).year())
    let prefix = isExpiring
        ? "planExpiresOn".localizedString
        : "planValidUntil".localizedString
    return "\(prefix) \(dateString)"
}
