import Domain
import SwiftUI

struct RecipeDetailView: View {
    let recipe: Recipe
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var model: RecipeFormModel?
    @State private var showEdit = false
    @State private var loadError: DomainError?

    var body: some View {
        ScrollView {
            if let model {
                VStack(alignment: .leading, spacing: KSpace.blockGap) {
                    Text("recipe.servings.count \(Text(model.servings ?? 0, format: .number))")
                        .font(KFont.body).foregroundStyle(KColor.textSecondary)
                    PerServingHero(title: "recipe.per_serving", nutrition: model.perServing)
                    KListCard {
                        ForEach(model.ingredients) { draft in
                            IngredientRow(draft: draft, nutrition: model.nutrition(of: draft))
                        }
                        KListRow(title: Text("recipe.total")) {
                            Text("recipe.total.value \(Text(model.totals.calories, format: .number.precision(.fractionLength(0))))")
                                .font(KFont.rowTitle).foregroundStyle(KColor.terracotta600)
                        }
                    }
                    Button("recipe.duplicate") {
                        if model.duplicate(using: env.recipes, copySuffix: String(localized: "recipe.copy.suffix")) { dismiss() }
                    }
                    .buttonStyle(.k(.secondary))
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.bottom, 24)
            } else if let loadError {
                Text(loadError.localizedText).font(KFont.body).foregroundStyle(KColor.terracotta600).padding()
            }
        }
        .background(KColor.sand100.ignoresSafeArea())
        .navigationTitle(Text(verbatim: recipe.name))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .primaryAction) { Button("action.edit") { showEdit = true } }
        }
        .task { load() }
        .sheet(isPresented: $showEdit, onDismiss: load) {
            if let model { RecipeFormView(model: model) }
        }
    }

    private func load() {
        do throws(DomainError) {
            let current = try env.recipes.findByID(recipe.id)
            model = try RecipeFormModel(editing: current, recipes: env.recipes, foods: env.foods)
        } catch {
            loadError = error
        }
    }
}
