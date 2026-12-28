import SwiftUI

struct WelcomeView: View {
    let onStart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Spacer()
            Text("K")
                .font(KFont.h1)
                .foregroundStyle(KColor.ink900)
                .frame(width: 54, height: 54)
                .background(KColor.azure400, in: .kRounded(KRadius.lg))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 10) {
                Text("app.name")
                    .font(KFont.display)
                    .tracking(-1.4)
                    .foregroundStyle(.white)
                Text("welcome.subtitle")
                    .font(.custom(KFont.family, size: 15, relativeTo: .body).weight(.semibold))
                    .foregroundStyle(KColor.onDarkMuted)
                    .frame(maxWidth: 280, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 12) {
                bullet("welcome.point1", KColor.azure400)
                bullet("welcome.point2", KColor.terracotta300)
                bullet("welcome.point3", KColor.olive500)
            }
            Spacer()
            VStack(spacing: 10) {
                Button("welcome.start", action: onStart)
                    .buttonStyle(.k(.onDark))
                Text("welcome.privacy")
                    .font(KFont.caption)
                    .foregroundStyle(KColor.onDarkSubtle)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 16)
        .background(KColor.ink900.ignoresSafeArea())
    }

    private func bullet(_ text: LocalizedStringKey, _ color: Color) -> some View {
        HStack(spacing: 10) {
            Circle().fill(color).frame(width: 6, height: 6).accessibilityHidden(true)
            Text(text)
                .font(KFont.body)
                .foregroundStyle(.white)
        }
    }
}

#Preview { WelcomeView {} }
