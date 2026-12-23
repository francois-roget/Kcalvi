import SwiftUI
import UIKit

/// Single entry point for typography. Every font is relative to a text style
/// so Dynamic Type keeps working.
enum KFont {
    static let family = "Manrope"

    private static func manrope(_ size: CGFloat, _ weight: Font.Weight, _ style: Font.TextStyle) -> Font {
        .custom(family, size: size, relativeTo: style).weight(weight)
    }

    static let heroNumber = manrope(44, .heavy, .largeTitle)
    static let display = manrope(40, .heavy, .largeTitle)
    static let stat = manrope(32, .heavy, .title)
    static let h1 = manrope(24, .heavy, .title2)
    static let h2 = manrope(18, .heavy, .title3)
    static let title = manrope(16, .heavy, .headline)
    static let rowTitle = manrope(15, .bold, .subheadline)
    static let body = manrope(14, .semibold, .subheadline)
    static let bodySm = manrope(13.5, .semibold, .footnote)
    static let caption = manrope(12, .semibold, .caption)
    static let captionBold = manrope(12, .bold, .caption)
    static let overline = manrope(11, .bold, .caption2)
    static let micro = manrope(10.5, .semibold, .caption2)
    static let tileValue = manrope(17, .heavy, .headline)
    static let tileUnit = manrope(11.5, .semibold, .caption2)
    static let action = manrope(13, .bold, .footnote)

    /// Letter spacing for the big numbers.
    static let heroTracking: CGFloat = -1.6

    /// True when Manrope was loaded from the bundle (otherwise SwiftUI silently
    /// falls back to the system font).
    static var isLoaded: Bool {
        !UIFont.fontNames(forFamilyName: family).isEmpty
    }

    /// UIKit-backed navigation titles ignore SwiftUI fonts, so set Manrope here.
    @MainActor
    static func applyNavigationBarAppearance() {
        func font(_ size: CGFloat, _ style: UIFont.TextStyle, _ name: String) -> UIFont {
            UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: .heavy))
        }
        let proxy = UINavigationBar.appearance()
        proxy.largeTitleTextAttributes = [
            .font: font(34, .largeTitle, "Manrope-ExtraBold"),
            .foregroundColor: UIColor(KColor.textPrimary),
        ]
        proxy.titleTextAttributes = [
            .font: font(17, .headline, "Manrope-ExtraBold"),
            .foregroundColor: UIColor(KColor.textPrimary),
        ]
    }
}
