import SwiftUI

/// Capsule progress bar (5 to 8 pt), used for the 7 days of the weekly budget.
struct KProgressBar: View {
    let value: Double
    let goal: Double
    var tint: Color = KColor.azure600
    var height: CGFloat = 6
    var onDark = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var fraction: Double {
        guard goal > 0 else { return 0 }
        return min(max(value / goal, 0), 1)
    }

    var body: some View {
        Capsule()
            .fill(onDark ? KColor.ink700 : KColor.sand400)
            .frame(height: height)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(value > goal ? KColor.feedbackOver : tint)
                        .frame(width: proxy.size.width * fraction)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.45), value: fraction)
            .accessibilityHidden(true)
    }
}
