import SwiftUI

struct KMacroTile: View {
    let kind: MacroKind
    let value: Double
    let goal: Double

    var body: some View {
        KCard(radius: KRadius.xxl, padding: EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12)) {
            VStack(alignment: .leading, spacing: 8) {
                Text(kind.name)
                    .font(KFont.caption)
                    .foregroundStyle(KColor.textSecondary)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value, format: .number.precision(.fractionLength(0)))
                        .font(KFont.tileValue)
                        .foregroundStyle(value > goal ? KColor.terracotta600 : KColor.textPrimary)
                        .contentTransition(.numericText())
                    Text("macro.goal \(Text(goal, format: .number.precision(.fractionLength(0))))")
                        .font(KFont.tileUnit)
                        .foregroundStyle(KColor.textTertiary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                KRingGauge.macro(kind, value: value, goal: goal, accessibilityText: spoken)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private var spoken: String {
        let name = String(localized: kind.name)
        let v = Int(value.rounded())
        let g = Int(goal.rounded())
        return value > goal
            ? String(localized: "a11y.macro.over \(name) \(v) \(g)")
            : String(localized: "a11y.macro \(name) \(v) \(g)")
    }
}
