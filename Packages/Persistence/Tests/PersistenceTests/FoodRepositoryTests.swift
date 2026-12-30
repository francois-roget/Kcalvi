import Domain
import Foundation
import Testing
@testable import Persistence

@MainActor
struct FoodRepositoryTests {
    let store: TestStore
    let foods: LocalFoodRepository
    let recipes: LocalRecipeRepository

    init() throws {
        store = try TestStore()
        foods = LocalFoodRepository(context: store.context)
        recipes = LocalRecipeRepository(context: store.context)
    }

    @Test func `Creates a food with its portions and reads it back in order`() throws {
        let id = UUID()
        let food = makeFood(id: id, portions: [
            makePortion(foodID: id, label: "1 c. à soupe", quantity: 15, position: 1),
            makePortion(foodID: id, label: "1 bol", quantity: 150, position: 0),
        ])
        _ = try foods.create(food)

        let loaded = try foods.findByID(id)
        #expect(loaded.name == "Riz")
        #expect(loaded.portions.map(\.label) == ["1 bol", "1 c. à soupe"])
        #expect(loaded.portions.allSatisfy { $0.foodID == id })
    }

    @Test func `Finds a food by its reference source, ignoring archived ones`() throws {
        var copy = makeFood()
        copy.source = "ciqual:9100"
        _ = try foods.create(copy)
        _ = try foods.create(makeFood())

        #expect(try foods.findBySource("ciqual:9100")?.id == copy.id)
        #expect(try foods.findBySource("ciqual:9101") == nil)

        try foods.archive(copy.id)
        #expect(try foods.findBySource("ciqual:9100") == nil)
    }

    @Test func `Rejects negative nutrition values (RM14)`() {
        #expect(throws: DomainError.negativeValue(field: "calories")) {
            try foods.create(makeFood(calories: -1))
        }
    }

    @Test func `Rejects a non-positive reference quantity`() throws {
        var food = makeFood()
        food.referenceQuantity = 0
        #expect(throws: DomainError.self) { try foods.create(food) }
        #expect(try store.count(FoodModel.self) == 0)
    }

    @Test func `Search matches name or brand, ignoring case and diacritics`() throws {
        _ = try foods.create(makeFood(name: "Crème dessert", brand: "Danone"))
        _ = try foods.create(makeFood(name: "Riz basmati", brand: nil))

        #expect(try foods.search("creme").map(\.name) == ["Crème dessert"])
        #expect(try foods.search("DANONE").map(\.name) == ["Crème dessert"])
        #expect(try foods.search("basm").map(\.name) == ["Riz basmati"])
        #expect(try foods.search("zzz").isEmpty)
    }

    @Test func `An empty search returns every non-archived food, sorted by name`() throws {
        _ = try foods.create(makeFood(name: "Pomme"))
        _ = try foods.create(makeFood(name: "Banane"))
        let archived = try foods.create(makeFood(name: "Ancien"))
        try foods.archive(archived.id)

        #expect(try foods.search("").map(\.name) == ["Banane", "Pomme"])
        #expect(try foods.search("   ").count == 2)
    }

    @Test func `Search does not load portions`() throws {
        let id = UUID()
        _ = try foods.create(makeFood(id: id, portions: [makePortion(foodID: id)]))
        #expect(try foods.search("").first?.portions.isEmpty == true)
    }

    @Test func `Update keeps the ids of surviving portions and diffs the rest`() throws {
        let id = UUID()
        let keep = makePortion(foodID: id, label: "1 bol", position: 0)
        let drop = makePortion(foodID: id, label: "1 pot", position: 1)
        _ = try foods.create(makeFood(id: id, portions: [keep, drop]))

        var edited = try foods.findByID(id)
        edited.name = "Riz complet"
        edited.portions = [
            FoodPortion(id: keep.id, foodID: id, label: "1 grand bol", quantity: 200, unit: "g", position: 0),
            makePortion(foodID: id, label: "1 c. à soupe", quantity: 15, position: 1),
        ]
        let updated = try foods.update(edited)

        #expect(updated.name == "Riz complet")
        #expect(updated.portions.map(\.label) == ["1 grand bol", "1 c. à soupe"])
        #expect(updated.portions.first?.id == keep.id)
        #expect(!updated.portions.contains { $0.id == drop.id })
        #expect(try store.count(FoodPortionModel.self) == 2)
    }

    @Test func `Archiving hides a food from search but keeps it readable`() throws {
        let food = try foods.create(makeFood())
        try foods.archive(food.id)
        #expect(try foods.search("").isEmpty)
        #expect(try foods.findByID(food.id).isArchived)
    }

    @Test func `Deleting a food deletes its portions`() throws {
        let id = UUID()
        _ = try foods.create(makeFood(id: id, portions: [makePortion(foodID: id)]))
        try foods.delete(id)
        #expect(try store.count(FoodModel.self) == 0)
        #expect(try store.count(FoodPortionModel.self) == 0)
    }

    @Test func `RM15 refuses to delete a food a recipe uses`() throws {
        let food = try foods.create(makeFood())
        let recipe = Recipe(name: "Bol", servings: 1)
        _ = try recipes.create(recipe, ingredients: [
            RecipeIngredient(recipeID: recipe.id, foodID: food.id, quantity: 100, unit: "g"),
        ])

        #expect(throws: DomainError.foodInUse(recipeIDs: [recipe.id])) {
            try foods.delete(food.id)
        }
        #expect(try store.count(FoodModel.self) == 1)
    }

    @Test func `A missing food is reported as not found`() {
        #expect(throws: DomainError.notFound(entity: "Food")) { try foods.findByID(UUID()) }
        #expect(throws: DomainError.notFound(entity: "Food")) { try foods.archive(UUID()) }
    }

    @Test func `Observing search emits the current list, then again after a save`() async throws {
        _ = try foods.create(makeFood(name: "Pomme"))
        var iterator = foods.observeSearch("").makeAsyncIterator()

        let first = await iterator.next()
        #expect(first?.map(\.name) == ["Pomme"])

        _ = try foods.create(makeFood(name: "Poire"))
        let second = await iterator.next()
        #expect(second?.map(\.name) == ["Poire", "Pomme"])
    }
}
