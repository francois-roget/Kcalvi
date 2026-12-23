import SwiftUI

/// Small tile on a dark background (label + value).
struct KStatTile: View {
    let label: LocalizedStringKey
    let value: Text

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(KFont.micro)
                .foregroundStyle(KColor.onDarkSubtle)
            value
                .font(KFont.rowTitle)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(KColor.ink900, in: .kRounded(KRadius.md))
        .accessibilityElement(children: .combine)
    }
}
