import SwiftUI

/// One card holding N rows separated by a divider (never one card per row).
struct KListCard<Content: View>: View {
    var radius: CGFloat = KRadius.listCard
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content()) { subviews in
                ForEach(subviews.indices, id: \.self) { index in
                    subviews[index]
                    if index < subviews.count - 1 {
                        Divider().padding(.leading, 16)
                    }
                }
            }
        }
        .background(KColor.card, in: .kRounded(radius))
        .clipShape(.kRounded(radius))
        .kShadow(.card)
    }
}

/// Row of a `KListCard`: title, optional detail, trailing content. Min height 44.
struct KListRow<Trailing: View>: View {
    let title: LocalizedStringKey
    var detail: Text?
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(KFont.rowTitle)
                    .foregroundStyle(KColor.textPrimary)
                if let detail {
                    detail
                        .font(KFont.caption)
                        .foregroundStyle(KColor.textSecondary)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: KSpace.minTouchTarget)
        .contentShape(.rect)
    }
}
