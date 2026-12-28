import Domain
import SwiftUI

struct ProfileSetupView: View {
    @Bindable var model: OnboardingModel
    let onContinue: () -> Void
    let onBack: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                OnboardingProgress(step: 1)
                VStack(alignment: .leading, spacing: 6) {
                    Text("profile.title").font(KFont.h1).foregroundStyle(KColor.textPrimary)
                    Text("profile.subtitle").font(KFont.body).foregroundStyle(KColor.textSecondary)
                }
                KField(label: "profile.name") {
                    TextField("profile.name.placeholder", text: $model.name)
                        .textContentType(.givenName)
                }
                sexChips
                HStack(alignment: .top, spacing: 10) {
                    numberField("profile.age", unit: "unit.years", value: $model.age, field: .age)
                    numberField("profile.height", unit: "unit.cm", value: $model.height, field: .height)
                }
                HStack(alignment: .top, spacing: 10) {
                    numberField("profile.weight", unit: "unit.kg", value: $model.weight, field: .weight)
                    numberField("profile.target", unit: "unit.kg", value: $model.targetWeight, field: .target)
                }
                activityList
                Button("action.continue") {
                    if model.validateProfile() { onContinue() }
                }
                .buttonStyle(.k(.primary))
                Button("action.back", action: onBack).buttonStyle(.k(.ghost, size: .medium))
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, KSpace.screenH)
            .padding(.vertical, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(KColor.sand100.ignoresSafeArea())
    }

    private var sexChips: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                KChip(title: "sex.male", isSelected: model.sex == .male) { model.sex = .male }
                KChip(title: "sex.female", isSelected: model.sex == .female) { model.sex = .female }
            }
            if model.errors[.sex] != nil {
                Text("profile.sex.required").font(KFont.micro).foregroundStyle(KColor.terracotta600)
            }
        }
    }

    private func numberField(
        _ label: LocalizedStringKey, unit: LocalizedStringKey, value: Binding<Double?>, field: OnboardingModel.Field
    ) -> some View {
        KField(label: label, unit: unit, error: model.errors[field].map { LocalizedStringKey($0.localizedText) }) {
            TextField("", value: value, format: .number)
                .keyboardType(.decimalPad)
        }
    }

    private var activityList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("profile.activity")
                .font(KFont.overline).textCase(.uppercase).tracking(1.2)
                .foregroundStyle(KColor.textSecondary)
            KListCard {
                ForEach(ActivityLevel.allCases, id: \.self) { level in
                    Button { model.activity = level } label: {
                        KListRow(title: Text(level.title), detail: Text(level.detail)) {
                            HStack(spacing: 6) {
                                Text("×\(activityMultiplier(for: level), format: .number)")
                                    .font(KFont.action)
                                    .foregroundStyle(model.activity == level ? KColor.azure600 : KColor.textTertiary)
                                if model.activity == level {
                                    Image(systemName: "checkmark").foregroundStyle(KColor.azure600)
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(model.activity == level ? .isSelected : [])
                }
            }
        }
    }
}

extension ActivityLevel {
    var title: LocalizedStringKey {
        switch self {
        case .sedentary: "activity.sedentary"
        case .light: "activity.light"
        case .active: "activity.active"
        case .veryActive: "activity.very_active"
        }
    }

    var detail: LocalizedStringKey {
        switch self {
        case .sedentary: "activity.sedentary.detail"
        case .light: "activity.light.detail"
        case .active: "activity.active.detail"
        case .veryActive: "activity.very_active.detail"
        }
    }
}

struct OnboardingProgress: View {
    /// 1-based current step out of 3.
    let step: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...3, id: \.self) { index in
                Capsule()
                    .fill(index <= step ? KColor.azure600 : KColor.sand400)
                    .frame(height: 4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("onboarding.step \(step) 3")
    }
}
