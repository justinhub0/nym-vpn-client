import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - NymComponents

/// Entry point for the Nym Components design-system library.
///
/// Call ``NymComponents/setup()`` once during app startup — typically in
/// `App.init()` or `applicationDidFinishLaunching(_:)` — before any
/// Components views are rendered.
///
/// ```swift
/// @main
/// struct MyApp: App {
///     init() {
///         NymComponents.setup()
///     }
///     var body: some Scene { ... }
/// }
/// ```
public enum NymComponents {
    /// Performs one-time setup required by the Components library.
    ///
    /// Currently this validates that the LabGrotesque font family is available
    /// and logs a warning if it is not. Font registration itself must be
    /// performed separately by including the font files in your app bundle and
    /// either:
    /// - listing them in `Info.plist` under `UIAppFonts` / `ATSApplicationFontsPath`, or
    /// - calling `CTFontManagerRegisterFontsForURL(_:_:_:)` (e.g. via
    ///   the Theme package's `NymFont.register()`).
    public static func setup() {
        validateFonts()
    }

    // MARK: - Private

    private static let requiredFonts = [
        "LabGrotesque-Regular",
        "LabGrotesque-Bold",
    ]

    private static func validateFonts() {
        for name in requiredFonts where !isFontRegistered(name) {
            print(
                """
                ⚠️ [NymComponents] Font '\(name)' is not registered. \
                Typography will fall back to the system font. \
                Register LabGrotesque fonts before using Components views \
                (e.g. call NymFont.register() from the Theme package).
                """
            )
        }
    }

    private static func isFontRegistered(_ name: String) -> Bool {
        #if canImport(UIKit)
        return UIFont(name: name, size: 12) != nil
        #elseif canImport(AppKit)
        return NSFont(name: name, size: 12) != nil
        #else
        return true
        #endif
    }
}
