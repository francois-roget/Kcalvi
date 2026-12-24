import Domain
import SwiftUI

struct AddEntryView: View {
    enum Filter { case all, favorites, foods, recipes }

    let date: Date
    @State var meal: MealType
    var onAdded: (String) -> Void = { _ in }

    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var filter: Filter = .all
    @State private var foods: [Food] = []
    @State private var recipes: [Recipe] = []
    @State private var recipeServing: [UUID: NutritionValues] = [:]
    @State private var quantity: QuantityModel?
    @State private var saveError: DomainError?

    private var shownFoods: [Food] {
        switch filter {
        case .all, .foods: foods
        case .favorites: foods.filter(\.isFavorite)
        case .recipes: []
        }
    }

    private var shownRecipes: [Recipe] {
        switch filter {
        case .all, .recipes: recipes
        case .favorites: recipes.filter(\.isFavorite)
        case .foods: []
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: KSpace.blockGap) {
                    mealPicker
                    filters
                    if shownFoods.isEmpty && shownRecipes.isEmpty {
                        KEmptyState(symbol: "magnifyingglass", title: "library.noresult.title", message: "add.noresult.message")
                    }
                    if !shownRecipes.isEmpty {
                        KListCard {
                            ForEach(shownRecipes) { recipe in
                                Button { pick(recipe) } label: { row(Text(verbatim: recipe.name), recipeDetail(recipe)) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                    if !shownFoods.isEmpty {
                        KListCard {
                            ForEach(shownFoods) { food in
                                Button { quantity = QuantityModel(subject: .food(food)) } label: {
                                    row(Text(verbatim: food.name), foodDetail(food))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if let saveError {
                        Text(saveError.localizedText).font(KFont.caption).foregroundStyle(KColor.terracotta600)
                    }
                }
                .padding(.horizontal, KSpace.screenH)
                .padding(.bottom, 24)
            }
            .background(KColor.sand100.ignoresSafeArea())
            .navigationTitle("add.title")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "library.search")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("action.cancel") { dismiss() } }
            }
            .task(id: query) {
                for await result in env.foods.observeSearch(query) { foods = result }
            }
            .task(id: query) {
                for await result in env.recipes.observeSearch(query) {
                    recipes = result
                    loadServings(for: result)
                }
            }
            .sheet(item: $quantity) { model in
                QuantitySheet(model: model, mealTitle: meal.title) { add(model) }
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    // MARK: Pieces

    private var mealPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(MealType.allCases, id: \.self) { type in
                    KChip(title: type.title, isSelected: meal == type) { meal = type }
                }
            }
        }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                KChip(title: "library.filter.all", isSelected: filter == .all) { filter = .all }
                KChip(title: "library.filter.favorites", isSelected: filter == .favorites) { filter = .favorites }
                KChip(title: "library.filter.foods", isSelected: filter == .foods) { filter = .foods }
                KChip(title: "library.filter.recipes", isSelected: filter == .recipes) { filter = .recipes }
            }
        }
    }

    private func row(_ title: Text, _ detail: Text) -> some View {
        KListRow(title: title, detail: detail) {
            Image(systemName: "plus.circle.fill")
                .font(.title3)
                .foregroundStyle(KColor.azure600)
                .accessibilityHidden(true)
        }
    }

    private func foodDetail(_ food: Food) -> Text {
        Text("library.food.detail \(Text(food.referenceQuantity, format: .number)) \(food.referenceUnit) \(Text(food.nutrition.calories, format: .number.precision(.fractionLength(0))))")
    }

    private func recipeDetail(_ recipe: Recipe) -> Text {
        Text("add.recipe.detail \(Text(recipeServing[recipe.id]?.calories ?? 0, format: .number.precision(.fractionLength(0))))")
    }

    // MARK: Actions

    private func loadServings(for recipes: [Recipe]) {
        let calories = (try? env.recipes.caloriesPerPortion(for: recipes)) ?? [:]
        for recipe in recipes {
            recipeServing[recipe.id] = NutritionValues(calories: calories[recipe.id] ?? 0, protein: 0, carbs: 0, fat: 0)
        }
    }

    /// Resolves the full per-serving nutrition of a recipe before opening the sheet.
    private func pick(_ recipe: Recipe) {
        do throws(DomainError) {
            let draft = try RecipeFormModel(editing: recipe, recipes: env.recipes, foods: env.foods)
            quantity = QuantityModel(subject: .recipe(recipe, perServing: draft.perServing))
        } catch {
            saveError = error
        }
    }

    private func add(_ model: QuantityModel) {
        guard let entry = model.makeEntry(date: date, meal: meal) else { return }
        do throws(DomainError) {
            _ = try env.diary.create(entry)
            updateFavorite(model)
            quantity = nil
            onAdded(entry.label)
            dismiss()
        } catch {
            saveError = error
        }
    }

    private func updateFavorite(_ model: QuantityModel) {
        switch model.subject {
        case .food(var food) where food.isFavorite != model.addToFavorites:
            food.isFavorite = model.addToFavorites
            _ = try? env.foods.update(food)
        case .recipe(var recipe, _) where recipe.isFavorite != model.addToFavorites:
            recipe.isFavorite = model.addToFavorites
            _ = try? env.recipes.update(recipe, ingredients: nil)
        default:
            break
        }
    }
}

extension QuantityModel: Identifiable {
    nonisolated var id: ObjectIdentifier { ObjectIdentifier(self) }
}
