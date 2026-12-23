import SwiftUI

struct KButtonStyle: ButtonStyle {
    enum Variant { case primary, secondary, onDark, ghost }
    enum Size { case large, medium }

    var variant: Variant = .primary
    var size: Size = .large

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(variant == .ghost ? KFont.action : KFont.title)
            .foregroundStyle(foreground)
            .frame(maxWidth: variant == .ghost ? nil : .infinity)
            .frame(height: size == .large ? 50 : 42)
            .padding(.horizontal, variant == .ghost ? 8 : 0)
            .background(background, in: .kRounded(KRadius.lg))
            .brightness(configuration.isPressed ? -0.08 : 0)
            .opacity(isEnabled ? 1 : 0.45)
            .contentShape(.rect)
    }

    private var foreground: Color {
        switch variant {
        case .primary: .white
        case .secondary: KColor.textPrimary
        case .onDark: KColor.ink900
        case .ghost: KColor.azure600
        }
    }

    private var background: Color {
        switch variant {
        case .primary: KColor.terracotta600
        case .secondary: KColor.sand300
        case .onDark: KColor.azure400
        case .ghost: .clear
        }
    }
}

extension ButtonStyle where Self == KButtonStyle {
    static func k(_ variant: KButtonStyle.Variant = .primary, size: KButtonStyle.Size = .large) -> KButtonStyle {
        KButtonStyle(variant: variant, size: size)
    }
}
