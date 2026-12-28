import SwiftUI

/// Color tokens backed by the asset catalog (light mode only for the MVP).
enum KColor {
    static let ink900 = Color("ink900")
    static let ink800 = Color("ink800")
    static let ink700 = Color("ink700")

    static let azure600 = Color("azure600")
    static let azure400 = Color("azure400")
    static let azure300 = Color("azure300")
    static let azure100 = Color("azure100")
    static let azure50 = Color("azure50")

    static let terracotta600 = Color("terracotta600")
    static let terracotta300 = Color("terracotta300")
    static let terracotta100 = Color("terracotta100")

    static let olive500 = Color("olive500")

    static let sand100 = Color("sand100")
    static let sand200 = Color("sand200")
    static let sand300 = Color("sand300")
    static let sand400 = Color("sand400")

    static let borderDefault = Color("borderDefault")
    static let borderSubtle = Color("borderSubtle")
    static let borderDashed = Color("borderDashed")
    static let borderInfo = Color("borderInfo")

    static let textPrimary = Color("textPrimary")
    static let textSecondary = Color("textSecondary")
    static let textTertiary = Color("textTertiary")
    static let textQuaternary = Color("textQuaternary")
    static let textDisabled = Color("textDisabled")

    static let onDarkPrimary = Color.white
    static let onDarkAccent = azure400
    static let onDarkMuted = Color("onDarkMuted")
    static let onDarkSubtle = Color("onDarkSubtle")

    static let card = Color.white

    /// Ring track on light backgrounds (#3C3C43 at 12 %).
    static let ringTrack = Color("ringTrack")
    /// Ring track on dark backgrounds (white at 18 %).
    static let ringTrackOnDark = Color.white.opacity(0.18)

    static let feedbackOver = terracotta600
    static let feedbackInTarget = azure600
    static let feedbackBurned = terracotta300
}
