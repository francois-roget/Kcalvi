import SwiftUI

struct KEmptyState: View {
    let symbol: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(KColor.azure600)
                .frame(width: 64, height: 64)
                .background(KColor.azure100, in: .kRounded(KRadius.xl))
                .accessibilityHidden(true)
            Text(title)
                .font(.custom(KFont.family, size: 19, relativeTo: .title3).weight(.heavy))
                .foregroundStyle(KColor.textPrimary)
                .multilineTextAlignment(.center)
            Text(message)
                .font(KFont.bodySm)
                .foregroundStyle(KColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
