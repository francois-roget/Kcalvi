import Domain
import Foundation
import Persistence

/// Draft of a recipe (also used read-only by the detail screen).
@MainActor @Observable
final class RecipeFormModel {
    struct IngredientDraft: Identifiable, Equatable {
        var id = UUID()
        var food: Food
        /// In the food's reference unit.
        var quantity: Double
        var portionID: UUID?
    }

    enum Field: Hashable { case name, servings, ingredients }

    private(set) var original: Recipe?

    var name = ""
    var servings: Double? = 1
    var ingredients: [IngredientDraft] = []
    var isFavorite = false
    private(set) var errors: [Field: DomainError] = [:]
    private(set) var deleteError: DomainError?

    var isEditing: Bool { original != nil }

    init() {}

    /// Loads an existing recipe with its ingredients.
    init(editing recipe: Recipe, recipes: any RecipeRepository, foods: any FoodRepository) throws(DomainError) {
        original = recipe
        name = recipe.name
        servings = recipe.servings
        isFavorite = recipe.isFavorite
        for ingredient in try recipes.ingredients(of: recipe.id) {
            let food = try foods.findByID(ingredient.foodID)
            ingredients.append(IngredientDraft(
                id: ingredient.id, food: food, quantity: ingredient.quantity, portionID: ingredient.portionID
            ))
        }
    }

    // MARK: Live totals (RM03, then F09)

    private var recipeID: UUID { original?.id ?? UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)) }

    var totals: NutritionValues {
        calculateRecipeTotals(ingredients: ingredients.map { draft in
            (RecipeIngredient(recipeID: recipeID, foodID: draft.food.id, quantity: draft.quantity, unit: draft.food.referenceUnit), draft.food)
        })
    }

    var perServing: NutritionValues {
        guard let servings, servings > 0 else { return .zero }
        return calculatePortionNutrition(recipeTotals: totals, servings: servings)
    }

    func nutrition(of draft: IngredientDraft) -> NutritionValues {
        calculateProportionalNutrition(food: draft.food, quantity: draft.quantity)
    }

    // MARK: Editing

    func add(food: Food, quantity: Double, portionID: UUID?) {
        ingredients.append(IngredientDraft(food: food, quantity: quantity, portionID: portionID))
    }

    func removeIngredient(_ id: UUID) { ingredients.removeAll { $0.id == id } }

    // MARK: Output

    func makeRecipe() -> (Recipe, [RecipeIngredient])? {
        var found: [Field: DomainError] = [:]
        if name.trimmingCharacters(in: .whitespaces).isEmpty { found[.name] = .invalidNumber(field: "Name") }
        if servings == nil || (servings ?? 0) <= 0 { found[.servings] = .outOfRange(field: "Servings", min: 1, max: 99) }
        if ingredients.isEmpty { found[.ingredients] = .invalidNumber(field: "Ingredients") }
        errors = found
        guard found.isEmpty, let servings else { return nil }

        var recipe = original ?? Recipe(name: "", servings: servings)
        recipe.name = name.trimmingCharacters(in: .whitespaces)
        recipe.servings = servings
        recipe.isFavorite = isFavorite
        let lines = ingredients.map {
            RecipeIngredient(
                id: $0.id, recipeID: recipe.id, foodID: $0.food.id,
                quantity: $0.quantity, unit: $0.food.referenceUnit, portionID: $0.portionID
            )
        }
        return (recipe, lines)
    }

    func save(using repository: any RecipeRepository) -> Bool {
        guard let (recipe, lines) = makeRecipe() else { return false }
        do throws(DomainError) {
            if isEditing { _ = try repository.update(recipe, ingredients: lines) } else { _ = try repository.create(recipe, ingredients: lines) }
            return true
        } catch {
            errors[.name] = error
            return false
        }
    }

    func delete(using repository: any RecipeRepository) -> Bool {
        guard let original else { return false }
        do throws(DomainError) {
            try repository.delete(original.id)
            return true
        } catch {
            deleteError = error
            return false
        }
    }

    /// Saves a copy of the edited recipe with new identifiers.
    func duplicate(using repository: any RecipeRepository, copySuffix: String) -> Bool {
        guard let original else { return false }
        let copy = Recipe(name: original.name + copySuffix, servings: original.servings, notes: original.notes)
        let lines = ingredients.map {
            RecipeIngredient(recipeID: copy.id, foodID: $0.food.id, quantity: $0.quantity, unit: $0.food.referenceUnit, portionID: $0.portionID)
        }
        do throws(DomainError) {
            _ = try repository.create(copy, ingredients: lines)
            return true
        } catch {
            deleteError = error
            return false
        }
    }
}
