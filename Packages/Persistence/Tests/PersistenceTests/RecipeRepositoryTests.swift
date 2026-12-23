import Domain
import Foundation
import Testing
@testable import Persistence

@MainActor
struct RecipeRepositoryTests {
    let store: TestStore
    let foods: LocalFoodRepository
    let recipes: LocalRecipeRepository

    init() throws {
        store = try TestStore()
        foods = LocalFoodRepository(context: store.context)
        recipes = LocalRecipeRepository(context: store.context)
    }

    private func ingredient(_ recipe: Recipe, _ food: Food, quantity: Double) -> RecipeIngredient {
        RecipeIngredient(recipeID: recipe.id, foodID: food.id, quantity: quantity, unit: "g")
    }

    @Test func `Creates a recipe with its ingredients`() throws {
        let rice = try foods.create(makeFood())
        let recipe = Recipe(name: "Bol de riz", servings: 2)
        _ = try recipes.create(recipe, ingredients: [ingredient(recipe, rice, quantity: 200)])

        #expect(try recipes.findByID(recipe.id).name == "Bol de riz")
        let stored = try recipes.ingredients(of: recipe.id)
        #expect(stored.count == 1)
        #expect(stored[0].recipeID == recipe.id)
        #expect(stored[0].quantity == 200)
    }

    @Test func `Rejects non-positive servings and negative quantities`() throws {
        let rice = try foods.create(makeFood())
        let bad = Recipe(name: "x", servings: 0)
        #expect(throws: DomainError.self) { try recipes.create(bad, ingredients: []) }

        let good = Recipe(name: "y", servings: 1)
        #expect(throws: DomainError.negativeValue(field: "quantity")) {
            try recipes.create(good, ingredients: [ingredient(good, rice, quantity: -5)])
        }
        #expect(try store.count(RecipeModel.self) == 0)
    }

    @Test func `Update diffs ingredients by id and nil leaves them untouched`() throws {
        let rice = try foods.create(makeFood())
        let recipe = Recipe(name: "Bol", servings: 1)
        let keep = ingredient(recipe, rice, quantity: 100)
        let drop = ingredient(recipe, rice, quantity: 50)
        _ = try recipes.create(recipe, ingredients: [keep, drop])

        var renamed = recipe
        renamed.name = "Grand bol"
        _ = try recipes.update(renamed, ingredients: nil)
        #expect(try recipes.ingredients(of: recipe.id).count == 2)

        var edited = keep
        edited.quantity = 300
        _ = try recipes.update(renamed, ingredients: [edited])
        let stored = try recipes.ingredients(of: recipe.id)
        #expect(stored.map(\.id) == [keep.id])
        #expect(stored[0].quantity == 300)
        #expect(try store.count(RecipeIngredientModel.self) == 1)
    }

    @Test func `Deleting a recipe deletes its ingredients but not the foods`() throws {
        let rice = try foods.create(makeFood())
        let recipe = Recipe(name: "Bol", servings: 1)
        _ = try recipes.create(recipe, ingredients: [ingredient(recipe, rice, quantity: 100)])

        try recipes.delete(recipe.id)
        #expect(try store.count(RecipeModel.self) == 0)
        #expect(try store.count(RecipeIngredientModel.self) == 0)
        #expect(try store.count(FoodModel.self) == 1)
    }

    @Test func `Archiving hides a recipe from search`() throws {
        let recipe = Recipe(name: "Soupe", servings: 4)
        _ = try recipes.create(recipe, ingredients: [])
        #expect(try recipes.search("sou").count == 1)
        try recipes.archive(recipe.id)
        #expect(try recipes.search("sou").isEmpty)
        #expect(try recipes.search("").isEmpty)
    }

    @Test func `Usages lists the ingredient rows referencing a food`() throws {
        let rice = try foods.create(makeFood())
        let other = try foods.create(makeFood(name: "Pâtes"))
        let recipe = Recipe(name: "Bol", servings: 1)
        _ = try recipes.create(recipe, ingredients: [
            ingredient(recipe, rice, quantity: 100), ingredient(recipe, other, quantity: 50),
        ])
        #expect(try recipes.usages(ofFood: rice.id).map(\.foodID) == [rice.id])
    }

    @Test func `Calories per portion match the domain calculation, batched over recipes`() throws {
        let rice = try foods.create(makeFood(calories: 130))  // 130 kcal / 100 g
        let oil = try foods.create(makeFood(name: "Huile", calories: 900))
        let bowl = Recipe(name: "Bol", servings: 2)
        let empty = Recipe(name: "Vide", servings: 1)
        _ = try recipes.create(bowl, ingredients: [
            ingredient(bowl, rice, quantity: 200), ingredient(bowl, oil, quantity: 10),
        ])
        _ = try recipes.create(empty, ingredients: [])

        let calories = try recipes.caloriesPerPortion(for: [bowl, empty])
        #expect(isClose(calories[bowl.id] ?? -1, (260 + 90) / 2))
        #expect(calories[empty.id] == 0)
        #expect(try recipes.caloriesPerPortion(for: []).isEmpty)
    }
}

private func isClose(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-9 }
