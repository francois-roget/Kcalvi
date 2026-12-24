import Domain
import Testing
@testable import Kcalvi

@MainActor
struct FoodFormModelTests {
    private func filled() -> FoodFormModel {
        let model = FoodFormModel()
        model.name = "Skyr"
        model.calories = 63
        model.protein = 11
        model.carbs = 4
        model.fat = 0.2
        return model
    }

    @Test func `Name and calories are required`() {
        let model = FoodFormModel()
        #expect(model.makeFood() == nil)
        #expect(model.errors[.name] != nil)
        #expect(model.errors[.calories] != nil)
    }

    @Test func `Negative values are refused (RM14)`() {
        let model = filled()
        model.protein = -1
        #expect(model.makeFood() == nil)
        #expect(model.errors[.protein] == .negativeValue(field: "Value"))
    }

    @Test func `Empty macros default to zero`() {
        let model = FoodFormModel()
        model.name = "Eau"
        model.calories = 0
        let food = model.makeFood()
        #expect(food?.nutrition == .zero)
    }

    @Test func `Portion needs a label and a positive quantity`() {
        let model = filled()
        model.addPortion()
        #expect(model.makeFood() == nil)
        model.portions[0].label = "1 pot"
        model.portions[0].quantity = 150
        let food = model.makeFood()
        #expect(food?.portions.first?.quantity == 150)
        #expect(food?.portions.first?.unit == "g")
    }

    @Test func `Preview uses the first portion`() {
        let model = filled()
        model.addPortion()
        model.portions[0].label = "1 pot"
        model.portions[0].quantity = 200
        #expect(model.preview?.quantity == 200)
        #expect(model.preview?.nutrition.calories == 126)
    }

    @Test func `Save then edit keeps the same food`() throws {
        let env = try AppEnvironment(inMemory: true)
        let model = filled()
        #expect(model.save(using: env.foods))
        let stored = try #require(try env.foods.search("Skyr").first)

        let edit = FoodFormModel(editing: stored)
        edit.calories = 70
        #expect(edit.save(using: env.foods))
        let all = try env.foods.search("")
        #expect(all.count == 1)
        #expect(all.first?.nutrition.calories == 70)
    }

    @Test func `Deleting a food used by a recipe is refused (RM15)`() throws {
        let env = try AppEnvironment(inMemory: true)
        let model = filled()
        #expect(model.save(using: env.foods))
        let food = try #require(try env.foods.search("Skyr").first)
        let recipe = Recipe(name: "Bowl", servings: 1)
        _ = try env.recipes.create(recipe, ingredients: [
            RecipeIngredient(recipeID: recipe.id, foodID: food.id, quantity: 100, unit: "g"),
        ])

        let edit = FoodFormModel(editing: food)
        #expect(!edit.delete(using: env.foods))
        #expect(edit.usedInRecipes == 1)  // the dialog offers "Archiver" instead
        #expect(edit.deleteError == nil)
        #expect(try env.foods.search("").count == 1)
    }

    @Test func `Archiving a used food hides it from the library but keeps the recipe whole`() throws {
        let env = try AppEnvironment(inMemory: true)
        #expect(filled().save(using: env.foods))
        let food = try #require(try env.foods.search("Skyr").first)
        let recipe = Recipe(name: "Bowl", servings: 1)
        _ = try env.recipes.create(recipe, ingredients: [
            RecipeIngredient(recipeID: recipe.id, foodID: food.id, quantity: 100, unit: "g"),
        ])

        #expect(FoodFormModel(editing: food).archive(using: env.foods))
        #expect(try env.foods.search("").isEmpty)
        #expect(try env.foods.findByID(food.id).isArchived)
        #expect(try env.recipes.ingredients(of: recipe.id).count == 1)
    }

    @Test func `A search term prefills the name and the saved food is exposed`() throws {
        let env = AppEnvironment.preview()
        let model = FoodFormModel(initialName: "Pomme")
        #expect(model.name == "Pomme")
        model.calories = 52
        #expect(model.save(using: env.foods))
        let saved = try #require(model.savedFood)
        #expect(saved.name == "Pomme")
        #expect(try env.foods.findByID(saved.id).nutrition.calories == 52)
    }
}
