import SwiftUI

/// Dark calories hero. One per screen.
struct KHeroCard: View {
    let consumed: Int
    let goal: Int
    let burned: Int
    let remaining: Int
    /// Nothing encoded yet today: the caption invites to start instead of repeating "Calories" (design 2s).
    var isEmptyDay = false

    @Environment(\.dynamicTypeSize) private var typeSize

    /// RM08 on net calories: activity gives calories back.
    private var isOver: Bool { consumed - burned > goal }

    var body: some View {
        KCard(tone: .dark, radius: KRadius.xxxxl,
              padding: EdgeInsets(top: 18, leading: 20, bottom: 18, trailing: 20)) {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 16) {
                    figures
                    ring
                }
            } else {
                HStack(spacing: 12) {
                    figures
                    Spacer(minLength: 0)
                    ring
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenSummary)
    }

    private var figures: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(consumed, format: .number)
                    .font(KFont.heroNumber)
                    .tracking(KFont.heroTracking)
                    .foregroundStyle(isOver ? KColor.terracotta300 : KColor.onDarkPrimary)
                    .contentTransition(.numericText())
                Text("hero.goal \(Text(goal, format: .number))")
                    .font(KFont.title)
                    .foregroundStyle(.white.opacity(0.55))
            }
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            Text(isEmptyDay ? "hero.empty" : "hero.calories")
                .font(KFont.bodySm)
                .foregroundStyle(KColor.onDarkMuted)
            HStack(spacing: 14) {
                Text("hero.burned \(Text(burned, format: .number))")
                    .foregroundStyle(KColor.terracotta300)
                if isOver {
                    Text("hero.over \(Text(consumed - burned - goal, format: .number))")
                        .foregroundStyle(KColor.terracotta300)
                } else {
                    Text("hero.remaining \(Text(remaining, format: .number))")
                        .foregroundStyle(KColor.azure400)
                }
            }
            .font(KFont.captionBold)
        }
    }

    private var ring: some View {
        KRingGauge.hero(value: Double(consumed), goal: Double(goal), accessibilityText: spokenSummary)
    }

    private var spokenSummary: String {
        String(localized: "a11y.hero \(consumed) \(goal) \(burned) \(remaining)")
    }
}
