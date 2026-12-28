import SwiftUI

/// Ring gauge with a centered SF Symbol.
///
/// Custom ring (`Circle().trim`) instead of the native `Gauge`: the system
/// `.accessoryCircularCapped` style is sized for widgets, so its stroke width
/// and track color cannot be controlled once scaled up.
struct KRingGauge: View {
    let value: Double
    let goal: Double
    var tint: Color = KColor.azure600
    let symbol: String
    var diameter: CGFloat = 54
    var lineWidth: CGFloat = 6
    var symbolSize: CGFloat = 22
    var onDark = false
    /// Spoken description, for example "Protéines, 82 grammes sur 100".
    var accessibilityText: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isOver: Bool { goal > 0 && value > goal }

    private var fraction: Double {
        guard goal > 0 else { return 0 }
        return min(max(value / goal, 0), 1)
    }

    private var ringColor: Color {
        guard isOver else { return tint }
        return onDark ? KColor.terracotta300 : KColor.terracotta600
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(onDark ? KColor.ringTrackOnDark : KColor.ringTrack, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(ringColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .timingCurve(0.4, 0, 0.2, 1, duration: 0.5), value: fraction)
            Image(systemName: symbol)
                .font(.system(size: symbolSize, weight: .semibold))
                .foregroundStyle(onDark ? Color.white : ringColor)
                .accessibilityHidden(true)
        }
        .padding(lineWidth / 2)
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }
}

extension KRingGauge {
    /// Hero size: 96 pt, 10 pt stroke, 34 pt symbol, azure400 on a white 18 % track.
    static func hero(value: Double, goal: Double, accessibilityText: String) -> KRingGauge {
        KRingGauge(
            value: value, goal: goal, tint: KColor.azure400, symbol: "flame.fill",
            diameter: 96, lineWidth: 10, symbolSize: 34, onDark: true,
            accessibilityText: accessibilityText
        )
    }

    /// Macro size: 54 pt, 6 pt stroke, 22 pt symbol in the macro color.
    static func macro(_ kind: MacroKind, value: Double, goal: Double, accessibilityText: String) -> KRingGauge {
        KRingGauge(
            value: value, goal: goal, tint: kind.tint, symbol: kind.symbol,
            diameter: 54, lineWidth: 6, symbolSize: 22, onDark: false,
            accessibilityText: accessibilityText
        )
    }
}
