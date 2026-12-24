import Domain
import SwiftUI

/// Quick activity entry (design 2m).
struct ActivityFormView: View {
    var onSaved: () -> Void = {}

    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var model = ActivityFormModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    kindGrid
                    if model.kind == .other {
                        KField(label: "activity.name") {
                            TextField("activity.name.placeholder", text: $model.customName)
                        }
                    }
                    durations
                    estimateHero
                    KField(label: "activity.calories", unit: "unit.kcal", error: error(.calories)) {
                        TextField("", value: caloriesBinding, format: .number).keyboardType(.numberPad)
                    }
                    KCard(tone: .warm) {
                        Text("activity.disclaimer")
                            .font(KFont.caption)
                            .foregroundStyle(KColor.textPrimary)
                    }
                    Button("action.save") {
                        if model.save(using: env.activities) {
                            onSaved()
                            dismiss()
                        }
                    }
                    .buttonStyle(.k(.primary))
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.vertical, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle("activity.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("action.cancel") { dismiss() } }
            }
        }
    }

    // MARK: Pieces

    private var kindGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(ActivityKind.allCases) { kind in
                let isSelected = model.kind == kind
                Button { model.select(kind) } label: {
                    HStack(spacing: 8) {
                        Image(systemName: kind.symbol).accessibilityHidden(true)
                        Text(kind.title)
                    }
                    .font(KFont.rowTitle)
                    .foregroundStyle(isSelected ? .white : KColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: KSpace.minTouchTarget + 6)
                    .background(isSelected ? KColor.ink800 : KColor.card, in: .kRounded(KRadius.lg))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private var durations: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(ActivityFormModel.quickDurations, id: \.self) { value in
                        KChip(title: "activity.minutes \(Int(value))", isSelected: model.minutes == value) {
                            model.setMinutes(value)
                        }
                    }
                }
            }
            KField(label: "activity.duration", unit: "unit.min", error: error(.minutes)) {
                TextField("", value: minutesBinding, format: .number).keyboardType(.decimalPad)
            }
        }
    }

    private var estimateHero: some View {
        KCard(tone: .dark, radius: KRadius.xxxl) {
            HStack(alignment: .firstTextBaseline) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(model.estimate, format: .number.precision(.fractionLength(0)))
                        .font(KFont.stat).foregroundStyle(KColor.terracotta300)
                    Text("unit.kcal").font(KFont.title).foregroundStyle(.white.opacity(0.55))
                }
                Spacer()
                Text("activity.rate \(Text(model.kind.kcalPerMinute, format: .number.precision(.fractionLength(1))))")
                    .font(KFont.caption).foregroundStyle(KColor.onDarkMuted)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Bindings

    private var minutesBinding: Binding<Double?> {
        Binding(get: { model.minutes }, set: { model.setMinutes($0) })
    }

    private var caloriesBinding: Binding<Double?> {
        Binding(get: { model.calories }, set: { model.setCalories($0) })
    }

    private func error(_ field: ActivityFormModel.Field) -> LocalizedStringKey? {
        model.errors[field].map { LocalizedStringKey($0.localizedText) }
    }
}

#Preview { ActivityFormView().environment(AppEnvironment.preview()) }
