import Domain
import SwiftUI

/// Goals after onboarding (design 2r): calorie goal, macros (automatic or manual), target weight.
struct GoalsScreen: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var model: GoalsModel?
    @State private var confirmDiscard = false

    var body: some View {
        Group {
            if let model { content(model) } else { Color.clear }
        }
        .background(KColor.sand100.ignoresSafeArea())
        .navigationTitle("goals.title")
        .navigationBarTitleDisplayMode(.inline)
        // The draft is only written by "Enregistrer": leaving with edits asks first so they are not lost silently.
        // Hiding the system back button also turns off the swipe-back gesture, which could not ask.
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    if model?.hasChanges == true { confirmDiscard = true } else { dismiss() }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left").fontWeight(.semibold)
                        Text("action.back")
                    }
                }
            }
        }
        .alert("goals.discard.title", isPresented: $confirmDiscard) {
            Button("goals.discard.action", role: .destructive) { dismiss() }
            Button("goals.discard.keep", role: .cancel) {}
        } message: {
            Text("goals.discard.message")
        }
        .onAppear {
            if model == nil, let profile = env.profile { model = GoalsModel(profile: profile) }
        }
    }

    private func content(_ model: GoalsModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: KSpace.blockGap) {
                hero(model)
                macroSection(model)
                weightSection(model)
                if let error = model.error {
                    Text(error.localizedText).font(KFont.caption).foregroundStyle(KColor.terracotta600)
                }
                Button("goals.save") {
                    guard model.save(using: env.profiles) else { return }
                    env.reconcileRecentBadges()
                    dismiss()
                }
                .buttonStyle(.k(.primary))
                .disabled(!model.hasChanges)
            }
            .padding(.horizontal, KSpace.screenH)
            .padding(.vertical, 16)
        }
    }

    // MARK: Pieces

    private func hero(_ model: GoalsModel) -> some View {
        KCard(tone: .dark, radius: KRadius.xxxl) {
            VStack(alignment: .leading, spacing: 12) {
                Text("goal.per_day").font(KFont.bodySm).foregroundStyle(KColor.onDarkMuted)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(model.dailyGoal, format: .number.precision(.fractionLength(0)))
                        .font(KFont.display).tracking(KFont.heroTracking).foregroundStyle(.white)
                        .contentTransition(.numericText())
                    Text("goals.week \(Text(model.weeklyBudget, format: .number.precision(.fractionLength(0))))")
                        .font(KFont.caption).foregroundStyle(KColor.onDarkMuted)
                }
                .accessibilityElement(children: .combine)
                HStack(spacing: 8) {
                    KStepButton(symbol: "minus", label: "settings.goal.decrease", onDark: true) { model.adjustGoal(steps: -1) }
                    KStepButton(symbol: "plus", label: "settings.goal.increase", onDark: true) { model.adjustGoal(steps: 1) }
                    Button("goals.recalculate") { model.recalculate() }
                        .buttonStyle(.k(.onDark, size: .medium))
                }
            }
        }
        .animation(.snappy, value: model.dailyGoal)
    }

    private func macroSection(_ model: GoalsModel) -> some View {
        @Bindable var model = model
        let share = model.energyShare
        return VStack(alignment: .leading, spacing: 8) {
            Text("goals.macros").font(KFont.overline).textCase(.uppercase).tracking(1.2).foregroundStyle(KColor.textSecondary)
            HStack(spacing: 7) {
                KChip(title: "goals.mode.auto", isSelected: model.mode == .automatic) { model.mode = .automatic }
                KChip(title: "goals.mode.manual", isSelected: model.mode == .manual) { model.mode = .manual }
            }
            ForEach(MacroKind.allCases, id: \.self) { kind in
                let fraction = switch kind {
                case .protein: share.protein
                case .carbs: share.carbs
                case .fat: share.fat
                }
                macroCard(model, kind, fraction)
            }
        }
    }

    private func macroCard(_ model: GoalsModel, _ kind: MacroKind, _ fraction: Double) -> some View {
        KCard(tone: .light) {
            VStack(spacing: 8) {
                HStack(spacing: 12) {
                    if model.mode == .manual {
                        KStepButton(symbol: "minus", label: "goals.macro.decrease") {
                            model.adjustMacro(kind, by: -GoalsModel.macroStep)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(kind.name).font(KFont.rowTitle).foregroundStyle(KColor.textPrimary)
                        Text("goals.macro.share \(Text(fraction, format: .percent.precision(.fractionLength(0))))")
                            .font(KFont.caption).foregroundStyle(KColor.textSecondary)
                    }
                    Spacer(minLength: 8)
                    Text("macro.grams \(Text(model.grams(of: kind), format: .number.precision(.fractionLength(0))))")
                        .font(KFont.title).foregroundStyle(kind.tint)
                        .contentTransition(.numericText())
                    if model.mode == .manual {
                        KStepButton(symbol: "plus", label: "goals.macro.increase") {
                            model.adjustMacro(kind, by: GoalsModel.macroStep)
                        }
                    }
                }
                KProgressBar(value: fraction, goal: 1, tint: kind.tint)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .animation(.snappy, value: model.grams(of: kind))
    }

    private func weightSection(_ model: GoalsModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("goals.weight").font(KFont.overline).textCase(.uppercase).tracking(1.2).foregroundStyle(KColor.textSecondary)
            KCard(tone: .light) {
                HStack(spacing: 12) {
                    KStepButton(symbol: "minus", label: "goals.target.decrease") {
                        model.adjustTargetWeight(by: -GoalsModel.weightStep)
                    }
                    VStack(spacing: 2) {
                        Text("goals.weight.target").font(KFont.caption).foregroundStyle(KColor.textSecondary)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(model.targetWeight, format: .number.precision(.fractionLength(1)))
                                .font(KFont.h1).foregroundStyle(KColor.textPrimary)
                                .contentTransition(.numericText())
                            Text("unit.kg").font(KFont.bodySm).foregroundStyle(KColor.textTertiary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                    KStepButton(symbol: "plus", label: "goals.target.increase") {
                        model.adjustTargetWeight(by: GoalsModel.weightStep)
                    }
                }
            }
            .animation(.snappy, value: model.targetWeight)
            KListCard {
                KListRow(title: Text("goals.weight.current")) { kilos(model.currentWeight) }
                KListRow(title: Text("goals.weight.pace")) {
                    Text("goals.weight.pace.value \(Text(model.weeklyRate, format: .number.precision(.fractionLength(0...2))))")
                        .font(KFont.rowTitle).foregroundStyle(KColor.textPrimary)
                }
                KListRow(title: Text("goals.weight.eta")) {
                    if let date = model.estimatedDate {
                        Text(date, format: .dateTime.month(.wide).year())
                            .font(KFont.rowTitle).foregroundStyle(KColor.textPrimary)
                    } else {
                        Text("goals.weight.eta.none").font(KFont.rowTitle).foregroundStyle(KColor.textTertiary)
                    }
                }
            }
        }
    }

    private func kilos(_ value: Double) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(value, format: .number.precision(.fractionLength(1))).font(KFont.rowTitle).foregroundStyle(KColor.textPrimary)
            Text("unit.kg").font(KFont.caption).foregroundStyle(KColor.textTertiary)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack { GoalsScreen() }
        .environment(AppEnvironment.preview(profile: UserProfile(
            name: "Alex", dailyCalorieGoal: 1600, proteinGoal: 130, carbGoal: 160, fatGoal: 45,
            startWeight: 85, currentWeight: 82, targetWeight: 78, sex: .male, age: 40, height: 180, activityLevel: .light
        )))
}
