import SwiftUI

/// Spacing, radii and shadows.
enum KSpace {
    static let screenH: CGFloat = 20
    static let blockGap: CGFloat = 12
    static let tileGap: CGFloat = 10
    static let minTouchTarget: CGFloat = 44
}

enum KRadius {
    static let sm: CGFloat = 12
    static let md: CGFloat = 14
    static let lg: CGFloat = 16
    static let xl: CGFloat = 18
    static let xxl: CGFloat = 20
    static let xxxl: CGFloat = 24
    static let xxxxl: CGFloat = 28
    /// Meals list card.
    static let listCard: CGFloat = 22
}

extension Shape where Self == RoundedRectangle {
    /// Continuous rounded rectangle, the only corner style used in the app.
    static func kRounded(_ radius: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
    }
}

enum KShadow {
    case card, raised, sheet

    var opacity: Double { self == .sheet ? 0.16 : 0.05 }
    var radius: CGFloat {
        switch self {
        case .card: 8
        case .raised: 12
        case .sheet: 24
        }
    }
    var y: CGFloat {
        switch self {
        case .card: 1
        case .raised: 2
        case .sheet: -6
        }
    }
}

extension View {
    func kShadow(_ shadow: KShadow) -> some View {
        self.shadow(color: KColor.ink800.opacity(shadow.opacity), radius: shadow.radius, y: shadow.y)
    }
}
