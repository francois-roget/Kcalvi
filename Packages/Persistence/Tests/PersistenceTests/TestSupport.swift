import Domain
import Foundation
import SwiftData
@testable import Persistence

/// An isolated in-memory store. Keep the container alive for the whole test: a context does
/// not retain it.
@MainActor
struct TestStore {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try PersistenceStack.makeContainer(inMemory: true)
    }

    func count<M: PersistentModel>(_ type: M.Type) throws -> Int {
        try context.fetchCount(FetchDescriptor<M>())
    }
}

func makeFood(
    id: UUID = UUID(),
    name: String = "Riz",
    brand: String? = nil,
    calories: Double = 130,
    portions: [FoodPortion] = []
) -> Food {
    Food(
        id: id, name: name, brand: brand,
        nutrition: NutritionValues(calories: calories, protein: 2.7, carbs: 28, fat: 0.3),
        referenceQuantity: 100, referenceUnit: "g", portions: portions
    )
}

func makePortion(foodID: UUID, label: String = "1 bol", quantity: Double = 150, position: Int = 0) -> FoodPortion {
    FoodPortion(foodID: foodID, label: label, quantity: quantity, unit: "g", position: position)
}

func makeDiaryEntry(
    foodID: UUID = UUID(),
    date: Date = .now,
    calories: Double = 200,
    label: String = "Riz"
) -> DiaryEntry {
    DiaryEntry(
        date: date, mealType: .lunch, source: .food(id: foodID, portionID: nil), quantity: 150, unit: "g",
        nutrition: NutritionValues(calories: calories, protein: 4, carbs: 42, fat: 0.5), label: label
    )
}

func makeProfile() -> UserProfile {
    UserProfile(
        name: "Alex", dailyCalorieGoal: 1900, proteinGoal: 130, carbGoal: 220, fatGoal: 55,
        startWeight: 80, currentWeight: 80, targetWeight: 72, sex: .male, age: 30, height: 180,
        activityLevel: .light
    )
}

func makeActivity(date: Date = .now, minutes: Double = 30, calories: Double = 141, name: String = "Marche") -> ActivityEntry {
    ActivityEntry(date: date, name: name, durationMinutes: minutes, caloriesBurned: calories)
}
