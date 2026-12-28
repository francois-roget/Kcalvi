import Charts
import Domain
import SwiftUI

/// Average net calories per logged day for each week, against the daily goal.
struct WeeklyBarsChart: View {
    /// Oldest first.
    let weeks: [WeeklyStats]
    let goal: Double

    private struct Bar: Identifiable {
        let id: Date
        let label: String
        let average: Double
    }

    private var bars: [Bar] {
        weeks.compactMap { week in
            guard let start = week.days.first?.date, let average = week.averageNet else { return nil }
            return Bar(id: start, label: start.formatted(.dateTime.day().month(.abbreviated)), average: average)
        }
    }

    var body: some View {
        Chart {
            ForEach(bars) { bar in
                BarMark(x: .value("progress.bars.week", bar.label), y: .value("progress.bars.kcal", bar.average))
                    .foregroundStyle(bar.average > goal ? KColor.terracotta600 : KColor.azure600)
                    .clipShape(.rect(cornerRadius: 4))
            }
            RuleMark(y: .value("progress.bars.goal", goal))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .foregroundStyle(KColor.textTertiary)
        }
        .chartXAxis { AxisMarks { _ in AxisValueLabel() } }
        .chartYScale(domain: 0...max(goal * 1.3, (bars.map(\.average).max() ?? 0) * 1.1))
        .chartXScale(domain: weeks.compactMap { $0.days.first?.date.formatted(.dateTime.day().month(.abbreviated)) })
        .frame(height: 150)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("progress.bars.a11y"))
        .accessibilityValue(Text(verbatim: bars.map { "\($0.label) : \(Int($0.average.rounded()))" }.joined(separator: ", ")))
    }
}
