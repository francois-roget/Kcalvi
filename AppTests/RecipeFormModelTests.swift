import Domain
import Testing
@testable import Kcalvi

@MainActor
struct RecipeFormModelTests {
    private let rice = Food(
        name: "Riz", nutrition: .init(calories: 130, protein: 2.7, carbs: 28, fat: 0.3),
        referenceQuantity: 100, referenceUnit: "g"
    )
    private let chicken = Food(
        name: "Poulet", nutrition: .init(calories: 165, protein: 31, carbs: 0, fat: 3.6),
        referenceQuantity: 100, referenceUnit: "g"
    )

    @Test func `Totals sum ingredients then divide by servings (RM03, F09)`() {
        let model = RecipeFormModel()
        model.servings = 2
        model.add(food: rice, quantity: 200, portionID: nil)
        model.add(food: chicken, quantity: 100, portionID: nil)
        #expect(model.totals.calories == 425)
        #expect(model.perServing.calories == 212.5)
    }

    @Test func `Zero or missing servings give zero per serving`() {
        let model = RecipeFormModel()
        model.add(food: rice, quantity: 100, portionID: nil)
        model.servings = nil
        #expect(model.perServing == .zero)
    }

    @Test func `Name, servings and an ingredient are required`() {
        let model = RecipeFormModel()
        model.servings = 0
        #expect(model.makeRecipe() == nil)
        #expect(Set(model.errors.keys) == [.name, .servings, .ingredients])
    }

    @Test func `Save, reload and edit through the repositories`() throws {
        let env = try AppEnvironment(inMemory: true)
        _ = try env.foods.create(rice)
        let model = RecipeFormModel()
        model.name = "Riz poulet"
        model.servings = 2
        model.add(food: rice, quantity: 200, portionID: nil)
        #expect(model.save(using: env.recipes))

        let stored = try #require(try env.recipes.search("Riz").first)
        let edit = try RecipeFormModel(editing: stored, recipes: env.recipes, foods: env.foods)
        #expect(edit.ingredients.count == 1)
        #expect(edit.perServing.calories == 130)
        edit.servings = 4
        #expect(edit.save(using: env.recipes))
        #expect(try env.recipes.findByID(stored.id).servings == 4)
    }

    @Test func `Duplicate creates an independent copy`() throws {
        let env = try AppEnvironment(inMemory: true)
        _ = try env.foods.create(rice)
        let model = RecipeFormModel()
        model.name = "Riz"
        model.add(food: rice, quantity: 100, portionID: nil)
        #expect(model.save(using: env.recipes))
        let stored = try #require(try env.recipes.search("Riz").first)
        let edit = try RecipeFormModel(editing: stored, recipes: env.recipes, foods: env.foods)
        #expect(edit.duplicate(using: env.recipes, copySuffix: " (copie)"))
        #expect(try env.recipes.search("").count == 2)
    }
}
