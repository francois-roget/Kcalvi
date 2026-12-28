import Domain
import SwiftUI

struct FoodFormView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var model: FoodFormModel
    @State private var confirmDelete = false

    private let onSaved: ((Food) -> Void)?

    init(editing food: Food? = nil, initialName: String = "", onSaved: ((Food) -> Void)? = nil) {
        _model = State(initialValue: FoodFormModel(editing: food, initialName: initialName))
        self.onSaved = onSaved
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    KField(label: "food.name", error: error(.name)) {
                        TextField("food.name.placeholder", text: $model.name)
                    }
                    referenceChips
                    HStack(alignment: .top, spacing: 10) {
                        number("food.calories", "unit.kcal", $model.calories, .calories)
                        number("macro.protein", "unit.g", $model.protein, .protein)
                    }
                    HStack(alignment: .top, spacing: 10) {
                        number("macro.carbs", "unit.g", $model.carbs, .carbs)
                        number("macro.fat", "unit.g", $model.fat, .fat)
                    }
                    portionsSection
                    previewCard
                    KCard(tone: .light) {
                        Toggle("food.favorite", isOn: $model.isFavorite)
                            .font(KFont.body)
                            .tint(KColor.azure600)
                    }
                    Button("action.save") {
                        guard model.save(using: env.foods) else { return }
                        if let food = model.savedFood { onSaved?(food) }
                        dismiss()
                    }
                        .buttonStyle(.k(.primary))
                    if model.isEditing { deleteButton }
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.vertical, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle(model.isEditing ? "food.title.edit" : "food.title.new")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("action.cancel") { dismiss() }
                }
            }
        }
    }

    private func error(_ field: FoodFormModel.Field) -> LocalizedStringKey? {
        model.errors[field].map { LocalizedStringKey($0.localizedText) }
    }

    private func number(
        _ label: LocalizedStringKey, _ unit: LocalizedStringKey, _ value: Binding<Double?>, _ field: FoodFormModel.Field
    ) -> some View {
        KField(label: label, unit: unit, error: error(field)) {
            TextField("", value: value, format: .number).keyboardType(.decimalPad)
        }
    }

    private var referenceChips: some View {
        HStack(spacing: 7) {
            KChip(title: "food.ref.100g", isSelected: model.reference == .per100g) { model.reference = .per100g }
            KChip(title: "food.ref.100ml", isSelected: model.reference == .per100ml) { model.reference = .per100ml }
            KChip(title: "food.ref.unit", isSelected: model.reference == .perUnit) { model.reference = .perUnit }
        }
    }

    private var portionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("food.portions")
                .font(KFont.overline).textCase(.uppercase).tracking(1.2)
                .foregroundStyle(KColor.textSecondary)
            ForEach($model.portions) { $portion in
                HStack(alignment: .top, spacing: 8) {
                    KField(label: "food.portion.label", error: error(.portion(portion.id))) {
                        TextField("food.portion.placeholder", text: $portion.label)
                    }
                    KField(label: "food.portion.quantity", unit: LocalizedStringKey(model.reference.unit)) {
                        TextField("", value: $portion.quantity, format: .number).keyboardType(.decimalPad)
                    }
                    Button("action.remove", systemImage: "minus.circle.fill") {
                        model.portions.removeAll { $0.id == portion.id }
                    }
                    .labelStyle(.iconOnly)
                    .foregroundStyle(KColor.terracotta600)
                    .frame(minWidth: KSpace.minTouchTarget, minHeight: KSpace.minTouchTarget)
                    .padding(.top, 16)
                }
            }
            Button("food.portion.add", action: model.addPortion)
                .buttonStyle(.k(.ghost, size: .medium))
        }
    }

    @ViewBuilder private var previewCard: some View {
        if let preview = model.preview {
            KCard(tone: .accent) {
                let n = preview.nutrition
                Text("food.preview \(Text(preview.quantity, format: .number)) \(model.reference.unit) \(Text(n.calories, format: .number.precision(.fractionLength(0)))) \(Text(n.protein, format: .number.precision(.fractionLength(1)))) \(Text(n.carbs, format: .number.precision(.fractionLength(1)))) \(Text(n.fat, format: .number.precision(.fractionLength(1))))")
                    .font(KFont.body)
                    .foregroundStyle(KColor.textPrimary)
            }
        }
    }

    private var deleteButton: some View {
        VStack(spacing: 6) {
            Button("food.delete", role: .destructive) { confirmDelete = true }
                .buttonStyle(.k(.danger, size: .medium))
            if let error = model.deleteError {
                Text(error.localizedText).font(KFont.caption).foregroundStyle(KColor.terracotta600)
            }
        }
        .frame(maxWidth: .infinity)
        .confirmationDialog("food.delete.confirm", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("food.delete", role: .destructive) { if model.delete(using: env.foods) { dismiss() } }
            Button("action.cancel", role: .cancel) {}
        }
        .confirmationDialog(
            "food.inuse.title",
            isPresented: Binding(get: { model.usedInRecipes != nil }, set: { if !$0 { model.usedInRecipes = nil } }),
            titleVisibility: .visible
        ) {
            Button("food.archive") { if model.archive(using: env.foods) { dismiss() } }
            Button("action.cancel", role: .cancel) {}
        } message: {
            Text("food.inuse.message \(model.usedInRecipes ?? 0)")
        }
    }
}

#Preview("Nouvel aliment") { FoodFormView().environment(AppEnvironment.preview()) }
