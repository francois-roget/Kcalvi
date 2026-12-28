import SwiftUI

struct KChip: View {
    let title: LocalizedStringKey
    var isSelected = false
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(isSelected ? KFont.captionBold : KFont.caption)
                .foregroundStyle(isSelected ? Color.white : KColor.textSecondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .frame(minHeight: KSpace.minTouchTarget)
                .background(isSelected ? KColor.ink800 : KColor.sand300, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
