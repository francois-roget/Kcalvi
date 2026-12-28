import SwiftUI

/// Container for a native `TextField`: label, unit, error message.
struct KField<Field: View>: View {
    let label: LocalizedStringKey
    var unit: LocalizedStringKey?
    var error: LocalizedStringKey?
    @ViewBuilder var field: () -> Field

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(KFont.micro)
                .foregroundStyle(KColor.textSecondary)
            HStack {
                field()
                    .font(KFont.title)
                    .foregroundStyle(KColor.textPrimary)
                if let unit {
                    Text(unit)
                        .font(KFont.caption)
                        .foregroundStyle(KColor.textTertiary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: KSpace.minTouchTarget)
            .background(KColor.card, in: .kRounded(KRadius.md))
            .overlay {
                RoundedRectangle(cornerRadius: KRadius.md, style: .continuous)
                    .strokeBorder(error == nil ? KColor.borderDefault : KColor.terracotta600, lineWidth: 1)
            }
            if let error {
                Text(error)
                    .font(KFont.micro)
                    .foregroundStyle(KColor.terracotta600)
            }
        }
    }
}
