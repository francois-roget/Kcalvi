import Domain
import SwiftUI

struct GoalSetupView: View {
    @Bindable var model: OnboardingModel
    let onFinish: () -> Void
    let onBack: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                OnboardingProgress(step: 3)
                hero
                VStack(alignment: .leading, spacing: 8) {
                    Text("goal.pace")
                        .font(KFont.overline).textCase(.uppercase).tracking(1.2)
                        .foregroundStyle(KColor.textSecondary)
                    HStack(spacing: 7) {
                        ForEach(OnboardingModel.paces, id: \.self) { pace in
                            KChip(title: "goal.pace.value \(Text(pace, format: .number))", isSelected: model.pace == pace) {
                                model.pace = pace
                            }
                        }
                    }
                }
                macros
                KCard(tone: .info) {
                    Text("goal.weekly_info").font(KFont.bodySm).foregroundStyle(KColor.textPrimary)
                }
                if let error = model.saveError {
                    Text(error.localizedText).font(KFont.caption).foregroundStyle(KColor.terracotta600)
                }
                Button("goal.create", action: onFinish).buttonStyle(.k(.primary))
                Button("action.back", action: onBack).buttonStyle(.k(.ghost, size: .medium))
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, KSpace.screenH)
            .padding(.vertical, 16)
        }
        .background(KColor.sand100.ignoresSafeArea())
    }

    private var hero: some View {
        KCard(tone: .dark, radius: KRadius.xxxxl, padding: EdgeInsets(top: 18, leading: 20, bottom: 18, trailing: 20)) {
            VStack(alignment: .leading, spacing: 12) {
                Text("goal.per_day")
                    .font(KFont.bodySm)
                    .foregroundStyle(KColor.onDarkMuted)
                Text(model.dailyGoal, format: .number.precision(.fractionLength(0)))
                    .font(KFont.display)
                    .tracking(-1.4)
                    .foregroundStyle(.white)
                HStack(spacing: 8) {
                    KStatTile(label: "goal.maintenance", value: Text(model.maintenance, format: .number.precision(.fractionLength(0))))
                    KStatTile(label: "goal.deficit", value: Text("−\(model.deficit, format: .number.precision(.fractionLength(0)))"))
                    KStatTile(label: "goal.week", value: Text(model.weeklyBudget, format: .number.precision(.fractionLength(0))))
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var macros: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("goal.macros")
                .font(KFont.overline).textCase(.uppercase).tracking(1.2)
                .foregroundStyle(KColor.textSecondary)
            KListCard {
                macroRow(.protein, model.macros.protein)
                macroRow(.carbs, model.macros.carbs)
                macroRow(.fat, model.macros.fat)
            }
        }
    }

    private func macroRow(_ kind: MacroKind, _ grams: Double) -> some View {
        KListRow(title: LocalizedStringKey(String(localized: kind.name))) {
            Text("macro.grams \(Text(grams, format: .number.precision(.fractionLength(0))))")
                .font(KFont.rowTitle)
                .foregroundStyle(kind.tint)
        }
    }
}
