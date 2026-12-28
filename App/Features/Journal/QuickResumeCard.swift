import SwiftUI

/// "Reprendre plus vite" (design 2s): shortcuts offered on an empty day.
struct QuickResumeCard: View {
    var canCopy: Bool
    var copyTitle: LocalizedStringKey = "resume.copy_yesterday"
    var onCopy: () -> Void
    var onFavorites: () -> Void

    var body: some View {
        KCard(tone: .light) {
            VStack(alignment: .leading, spacing: 4) {
                Text("resume.title")
                    .font(KFont.rowTitle).foregroundStyle(KColor.textPrimary)
                Text("resume.message")
                    .font(KFont.caption).foregroundStyle(KColor.textTertiary)
                HStack(spacing: 8) {
                    if canCopy {
                        Button(copyTitle, action: onCopy)
                    }
                    Button("resume.favorites", action: onFavorites)
                }
                .buttonStyle(.k(.secondary, size: .medium))
                .padding(.top, 8)
            }
        }
    }
}

#Preview { QuickResumeCard(canCopy: true, onCopy: {}, onFavorites: {}).padding().background(KColor.sand100) }
