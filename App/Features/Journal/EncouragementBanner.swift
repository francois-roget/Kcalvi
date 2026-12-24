import Domain
import SwiftUI

/// F24: a short supportive message. Never worded as a failure (RM08).
struct EncouragementBanner: View {
    let message: Encouragement

    var body: some View {
        KCard(tone: .accent) {
            VStack(alignment: .leading, spacing: 2) {
                switch message {
                case .dayInTarget:
                    Text("encourage.in_target.title").font(KFont.rowTitle)
                    Text("encourage.in_target.body").font(KFont.caption)
                case .dayAboveButWeekHolds(let remaining):
                    Text("encourage.above.title").font(KFont.rowTitle)
                    Text("encourage.above.body \(Text(remaining, format: .number.precision(.fractionLength(0))))").font(KFont.caption)
                }
            }
            .foregroundStyle(KColor.textPrimary)
        }
        .accessibilityElement(children: .combine)
    }
}
