import SwiftUI

enum KCardTone {
    case light, dark, info, accent, warm, muted, dashed
}

/// Surface container. At most one `.dark` card per screen (the hero).
struct KCard<Content: View>: View {
    var tone: KCardTone = .light
    var radius: CGFloat = KRadius.xxl
    var padding: EdgeInsets = EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill, in: .kRounded(radius))
            .overlay { border }
            .modifier(CardShadow(enabled: tone == .light))
    }

    private var fill: Color {
        switch tone {
        case .light: KColor.card
        case .dark: KColor.ink800
        case .info: KColor.azure50
        case .accent: KColor.azure100
        case .warm: KColor.terracotta100
        case .muted: KColor.sand200
        case .dashed: .clear
        }
    }

    @ViewBuilder private var border: some View {
        switch tone {
        case .info:
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(KColor.borderInfo, lineWidth: 1)
        case .dashed:
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(KColor.borderDashed, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        default:
            EmptyView()
        }
    }
}

private struct CardShadow: ViewModifier {
    let enabled: Bool
    func body(content: Content) -> some View {
        if enabled { content.kShadow(.card) } else { content }
    }
}
