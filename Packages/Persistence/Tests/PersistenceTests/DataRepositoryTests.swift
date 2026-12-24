import Domain
import Foundation
import Testing
@testable import Persistence

@MainActor
struct DataRepositoryTests {
    @Test func `Erasing removes every kind of stored data`() throws {
        let store = try TestStore()
        let context = store.context
        let food = try LocalFoodRepository(context: context).create(
            makeFood(portions: [makePortion(foodID: UUID())])
        )
        _ = try LocalRecipeRepository(context: context).create(
            Recipe(name: "Bol", servings: 2),
            ingredients: [RecipeIngredient(recipeID: UUID(), foodID: food.id, quantity: 100, unit: "g")]
        )
        _ = try LocalDiaryRepository(context: context).create(makeDiaryEntry(foodID: food.id))
        _ = try LocalActivityRepository(context: context).create(makeActivity())
        _ = try LocalWeightRepository(context: context).create(WeightEntry(date: .now, weight: 80))
        _ = try LocalProfileRepository(context: context).create(makeProfile())
        context.insert(BadgeModel(Badge(type: .dailyGoalMet, earnedDate: .now, periodStart: .now, periodEnd: .now)))
        try context.save()

        try LocalDataRepository(context: context).eraseAll()

        #expect(try store.count(FoodModel.self) == 0)
        #expect(try store.count(FoodPortionModel.self) == 0)
        #expect(try store.count(RecipeModel.self) == 0)
        #expect(try store.count(RecipeIngredientModel.self) == 0)
        #expect(try store.count(DiaryEntryModel.self) == 0)
        #expect(try store.count(ActivityEntryModel.self) == 0)
        #expect(try store.count(WeightEntryModel.self) == 0)
        #expect(try store.count(BadgeModel.self) == 0)
        #expect(try LocalProfileRepository(context: context).current() == nil)
    }

    @Test func `Erasing an empty store is harmless and the store stays usable`() throws {
        let store = try TestStore()
        try LocalDataRepository(context: store.context).eraseAll()
        _ = try LocalProfileRepository(context: store.context).create(makeProfile())
        #expect(try LocalProfileRepository(context: store.context).current() != nil)
    }
}
