import SwiftUI

/// Transient confirmation, shown at the bottom via `safeAreaInset`.
struct KToast: View {
    let message: LocalizedStringKey

    var body: some View {
        HStack {
            Text(message)
                .font(KFont.action)
                .foregroundStyle(.white)
            Spacer(minLength: 8)
            Image(systemName: "checkmark")
                .foregroundStyle(KColor.azure400)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
        .background(KColor.ink800, in: .kRounded(KRadius.lg))
        .padding(.horizontal, KSpace.screenH)
        .transition(.opacity.combined(with: .offset(y: 8)))
    }
}

extension View {
    /// Shows a toast for 2.2 s whenever `message` becomes non-nil.
    func kToast(_ message: Binding<LocalizedStringKey?>) -> some View {
        safeAreaInset(edge: .bottom) {
            if let text = message.wrappedValue {
                KToast(message: text)
                    .task {
                        try? await Task.sleep(for: .seconds(2.2))
                        withAnimation { message.wrappedValue = nil }
                    }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: message.wrappedValue != nil)
    }
}
