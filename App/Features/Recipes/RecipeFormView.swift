import Domain
import SwiftUI

struct RecipeFormView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var model: RecipeFormModel
    @State private var showPicker = false
    @State private var confirmDelete = false

    init(model: RecipeFormModel = RecipeFormModel()) {
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    KField(label: "recipe.name", error: error(.name)) {
                        TextField("recipe.name.placeholder", text: $model.name)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        KField(label: "recipe.servings", error: error(.servings)) {
                            TextField("", value: $model.servings, format: .number).keyboardType(.decimalPad)
                        }
                        Text("recipe.servings.help \(Text(model.servings ?? 0, format: .number))")
                            .font(KFont.micro).foregroundStyle(KColor.textSecondary)
                    }
                    ingredientsSection
                    hero
                    KCard(tone: .light) {
                        Toggle("food.favorite", isOn: $model.isFavorite).font(KFont.body).tint(KColor.azure600)
                    }
                    Button("action.save") { if model.save(using: env.recipes) { dismiss() } }
                        .buttonStyle(.k(.primary))
                    if model.isEditing { deleteButton }
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.vertical, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle(model.isEditing ? "recipe.title.edit" : "recipe.title.new")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("action.cancel") { dismiss() } }
            }
            .sheet(isPresented: $showPicker) {
                IngredientPickerView { food, quantity, portionID in
                    model.add(food: food, quantity: quantity, portionID: portionID)
                }
            }
        }
    }

    private func error(_ field: RecipeFormModel.Field) -> LocalizedStringKey? {
        model.errors[field].map { LocalizedStringKey($0.localizedText) }
    }

    private var ingredientsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("recipe.ingredients")
                .font(KFont.overline).textCase(.uppercase).tracking(1.2)
                .foregroundStyle(KColor.textSecondary)
            if !model.ingredients.isEmpty {
                KListCard {
                    ForEach(model.ingredients) { draft in
                        IngredientRow(draft: draft, nutrition: model.nutrition(of: draft)) {
                            model.removeIngredient(draft.id)
                        }
                    }
                }
            }
            Button { showPicker = true } label: {
                Text("recipe.ingredient.add")
                    .font(KFont.action)
                    .foregroundStyle(KColor.azure600)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .overlay {
                        RoundedRectangle(cornerRadius: KRadius.lg, style: .continuous)
                            .strokeBorder(KColor.borderDashed, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    }
            }
            if model.errors[.ingredients] != nil {
                Text("recipe.error.no_ingredients").font(KFont.micro).foregroundStyle(KColor.terracotta600)
            }
        }
    }

    private var hero: some View {
        PerServingHero(title: "recipe.per_serving.auto", nutrition: model.perServing)
    }

    private var deleteButton: some View {
        VStack(spacing: 6) {
            Button("recipe.delete", role: .destructive) { confirmDelete = true }
                .buttonStyle(.k(.danger, size: .medium))
            if let error = model.deleteError {
                Text(error.localizedText).font(KFont.caption).foregroundStyle(KColor.terracotta600)
            }
        }
        .frame(maxWidth: .infinity)
        .confirmationDialog("recipe.delete.confirm", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("recipe.delete", role: .destructive) { if model.delete(using: env.recipes) { dismiss() } }
            Button("action.cancel", role: .cancel) {}
        }
    }
}

struct IngredientRow: View {
    let draft: RecipeFormModel.IngredientDraft
    let nutrition: NutritionValues
    var onRemove: (() -> Void)?

    var body: some View {
        KListRow(
            title: Text(verbatim: draft.food.name),
            detail: Text("recipe.ingredient.detail \(Text(draft.quantity, format: .number)) \(draft.food.referenceUnit)")
        ) {
            HStack(spacing: 4) {
                Text(nutrition.calories, format: .number.precision(.fractionLength(0)))
                    .font(KFont.rowTitle).foregroundStyle(KColor.textPrimary)
                Text("unit.kcal").font(KFont.caption).foregroundStyle(KColor.textTertiary)
                if let onRemove {
                    Button("action.remove", systemImage: "minus.circle.fill", action: onRemove)
                        .labelStyle(.iconOnly)
                        .foregroundStyle(KColor.terracotta600)
                        .frame(minWidth: KSpace.minTouchTarget, minHeight: KSpace.minTouchTarget)
                }
            }
        }
    }
}

/// Dark hero with calories and macros per serving. Shared by the form and the detail.
struct PerServingHero: View {
    let title: LocalizedStringKey
    let nutrition: NutritionValues

    var body: some View {
        KCard(tone: .dark, radius: KRadius.xxxl, padding: EdgeInsets(top: 16, leading: 18, bottom: 16, trailing: 18)) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(KFont.bodySm).foregroundStyle(KColor.onDarkMuted)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(nutrition.calories, format: .number.precision(.fractionLength(0)))
                            .font(KFont.stat).foregroundStyle(.white).contentTransition(.numericText())
                        Text("unit.kcal").font(KFont.caption).foregroundStyle(KColor.onDarkMuted)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    macro("macro.protein", nutrition.protein)
                    macro("macro.carbs", nutrition.carbs)
                    macro("macro.fat", nutrition.fat)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func macro(_ key: LocalizedStringKey, _ value: Double) -> some View {
        HStack(spacing: 4) {
            Text(key)
            Text("macro.grams \(Text(value, format: .number.precision(.fractionLength(1))))")
        }
        .font(.custom(KFont.family, size: 11.5, relativeTo: .caption2).weight(.semibold))
        .foregroundStyle(KColor.onDarkMuted)
    }
}
