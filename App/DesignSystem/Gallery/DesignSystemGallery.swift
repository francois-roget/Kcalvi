import SwiftUI

/// Visual catalog of the custom components. Previews cover normal, empty,
/// over-goal and large-text states.
struct DesignSystemGallery: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                section("Héro") {
                    KHeroCard(consumed: 1245, goal: 1600, burned: 210, remaining: 355)
                    KHeroCard(consumed: 0, goal: 1600, burned: 0, remaining: 1600, isEmptyDay: true)
                    KHeroCard(consumed: 1850, goal: 1600, burned: 0, remaining: -250)
                }
                section("Macros") {
                    HStack(spacing: KSpace.tileGap) {
                        KMacroTile(kind: .protein, value: 82, goal: 100)
                        KMacroTile(kind: .carbs, value: 125, goal: 160)
                        KMacroTile(kind: .fat, value: 70, goal: 60)
                    }
                }
                section("Anneaux") {
                    HStack(spacing: 20) {
                        KRingGauge.macro(.protein, value: 0, goal: 100, accessibilityText: "vide")
                        KRingGauge.macro(.carbs, value: 60, goal: 100, accessibilityText: "moitié")
                        KRingGauge.macro(.fat, value: 130, goal: 100, accessibilityText: "dépassé")
                    }
                }
                section("Cartes") {
                    ForEach([KCardTone.light, .info, .accent, .warm, .muted, .dashed], id: \.self) { tone in
                        KCard(tone: tone) { Text("Carte \(String(describing: tone))").font(KFont.body) }
                    }
                }
                section("Boutons") {
                    Button("Continuer") {}.buttonStyle(.k(.primary))
                    Button("Annuler") {}.buttonStyle(.k(.secondary, size: .medium))
                    Button("Commencer") {}.buttonStyle(.k(.onDark))
                        .padding().background(KColor.ink900, in: .kRounded(KRadius.lg))
                    Button("Désactivé") {}.buttonStyle(.k(.primary)).disabled(true)
                    Button("Voir tout") {}.buttonStyle(.k(.ghost, size: .medium))
                }
                section("Puces") {
                    HStack { KChip(title: "Tout", isSelected: true); KChip(title: "Favoris"); KChip(title: "Recettes") }
                }
                section("Barres") {
                    KProgressBar(value: 40, goal: 100)
                    KProgressBar(value: 130, goal: 100)
                }
                section("Champs") {
                    KField(label: "Calories", unit: "kcal") { TextField("0", text: .constant("120")) }
                    KField(label: "Calories", unit: "kcal", error: "Valeur négative refusée") {
                        TextField("0", text: .constant("-5"))
                    }
                }
                section("État vide") {
                    KEmptyState(symbol: "tray", title: "Rien encore", message: "Ajoute un premier aliment.")
                }
                section("Toast") { KToast(message: "Banane retirée") }
            }
            .padding(KSpace.screenH)
        }
        .background(KColor.sand100)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(KFont.overline).textCase(.uppercase).tracking(1.2)
                .foregroundStyle(KColor.textSecondary)
            content()
        }
    }
}

extension KCardTone: Hashable {}

#Preview("Galerie") { DesignSystemGallery() }
#Preview("Galerie AX3") { DesignSystemGallery().dynamicTypeSize(.accessibility3) }
