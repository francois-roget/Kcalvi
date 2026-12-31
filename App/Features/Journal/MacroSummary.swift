import Domain
import SwiftUI

/// Protein, carbohydrate and fat of a nutrition value, on one line.
struct MacroSummary: View {
    let nutrition: NutritionValues

    var body: some View {
        HStack(spacing: 14) {
            macro(.protein, nutrition.protein)
            macro(.carbs, nutrition.carbs)
            macro(.fat, nutrition.fat)
        }
        .accessibilityElement(children: .combine)
    }

    private func macro(_ kind: MacroKind, _ value: Double) -> some View {
        HStack(spacing: 4) {
            Circle().fill(kind.tint).frame(width: 8, height: 8).accessibilityHidden(true)
            Text("quantity.macro \(Text(kind.name)) \(Text(value, format: .number.precision(.fractionLength(1))))")
                .font(KFont.caption)
                .foregroundStyle(KColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}
