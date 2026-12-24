import Charts
import Domain
import SwiftUI

/// Weight line (F27) with an optional dashed target line, drawn for a dark card.
struct WeightChart: View {
    /// Any order: points are placed by date.
    let entries: [WeightEntry]
    var target: Double?
    var height: CGFloat = 110

    var body: some View {
        if entries.isEmpty {
            Text("weight.chart.empty")
                .font(KFont.caption).foregroundStyle(KColor.onDarkMuted)
                .frame(maxWidth: .infinity, minHeight: height)
        } else {
            Chart {
                ForEach(entries) { entry in
                    LineMark(x: .value("weight.chart.date", entry.date), y: .value("weight.chart.kg", entry.weight))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(KColor.azure400)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    PointMark(x: .value("weight.chart.date", entry.date), y: .value("weight.chart.kg", entry.weight))
                        .foregroundStyle(KColor.azure400)
                        .symbolSize(28)
                }
                if let target {
                    RuleMark(y: .value("weight.chart.target", target))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(.white.opacity(0.45))
                }
            }
            .chartYScale(domain: yDomain)
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: height)
            .accessibilityLabel(Text("weight.chart.a11y \(entries.count)"))
        }
    }

    private var yDomain: ClosedRange<Double> {
        let values = entries.map(\.weight) + (target.map { [$0] } ?? [])
        let low = (values.min() ?? 0) - 1
        let high = (values.max() ?? 1) + 1
        return low...high
    }
}
