import SwiftUI

/// Weekly budget summary: remaining calories, one bar per day, total / budget.
struct WeeklyBudgetCard: View {
    let days: [Int?]
    let consumed: Int
    let budget: Int

    private var remaining: Int { budget - consumed }

    var body: some View {
        KCard(tone: .accent, radius: KRadius.xxl) {
            VStack(alignment: .leading, spacing: 10) {
                Text("budget.title")
                    .font(KFont.overline)
                    .textCase(.uppercase)
                    .tracking(1.2)
                    .foregroundStyle(KColor.textSecondary)
                Text("budget.remaining \(Text(remaining, format: .number))")
                    .font(KFont.h2)
                    .foregroundStyle(KColor.textPrimary)
                HStack(spacing: 5) {
                    ForEach(days.indices, id: \.self) { index in
                        KProgressBar(
                            value: Double(days[index] ?? 0),
                            goal: Double(budget) / 7,
                            height: 8
                        )
                    }
                }
                Text("budget.total \(Text(consumed, format: .number)) \(Text(budget, format: .number))")
                    .font(KFont.caption)
                    .foregroundStyle(KColor.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
