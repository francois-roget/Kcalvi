import SwiftUI

/// Round minus/plus button of a stepper. `label` is the VoiceOver name (e.g. "Diminuer de 50").
struct KStepButton: View {
    let symbol: String
    let label: LocalizedStringKey
    var onDark = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(onDark ? KColor.ink900 : KColor.textPrimary)
                .frame(width: KSpace.minTouchTarget, height: KSpace.minTouchTarget)
                .background(onDark ? KColor.azure400 : KColor.sand300, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
