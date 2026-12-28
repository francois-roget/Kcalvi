import Domain
import Foundation
import Testing
@testable import Kcalvi

@MainActor
struct JournalTests {
    private func skyr(portions: [FoodPortion] = []) -> Food {
        Food(
            name: "Skyr", nutrition: .init(calories: 63, protein: 11, carbs: 4, fat: 0.2),
            referenceQuantity: 100, referenceUnit: "g", portions: portions
        )
    }

    @Test func `Quantity recomputes nutrition proportionally (RM02)`() {
        let model = QuantityModel(subject: .food(skyr()))
        #expect(model.quantity == 100)
        model.quantity = 200
        #expect(model.nutrition.calories == 126)
        model.quantity = nil
        #expect(model.nutrition == .zero)
        #expect(model.makeEntry(date: Date(), meal: .lunch) == nil)
    }

    @Test func `Median portion is preselected and detaches when edited by hand`() {
        let id = UUID()
        let food = skyr(portions: [
            FoodPortion(foodID: id, label: "petit", quantity: 50, unit: "g", position: 0),
            FoodPortion(foodID: id, label: "pot", quantity: 150, unit: "g", position: 1),
            FoodPortion(foodID: id, label: "grand", quantity: 250, unit: "g", position: 2),
        ])
        let model = QuantityModel(subject: .food(food))
        #expect(model.quantity == 150)
        #expect(model.selectedPortion?.label == "pot")
        model.quantity = 160
        model.quantityEdited()
        #expect(model.selectedPortion == nil)
    }

    @Test func `Recipe entries multiply the per-serving values`() {
        let recipe = Recipe(name: "Bowl", servings: 2)
        let model = QuantityModel(subject: .recipe(recipe, perServing: .init(calories: 300, protein: 20, carbs: 30, fat: 10)))
        model.quantity = 1.5
        #expect(model.nutrition.calories == 450)
        let entry = model.makeEntry(date: Date(), meal: .dinner)
        #expect(entry?.source == .recipe(id: recipe.id))
        #expect(entry?.unit == "portion")
    }

    @Test func `Entry is frozen: editing the food later does not change history (RM16)`() throws {
        let env = try AppEnvironment(inMemory: true)
        var food = try env.foods.create(skyr())
        let model = QuantityModel(subject: .food(food))
        let entry = try #require(model.makeEntry(date: Date(), meal: .breakfast))
        _ = try env.diary.create(entry)

        food.nutrition.calories = 999
        _ = try env.foods.update(food)
        let stored = try #require(try env.diary.entries(on: Date()).first)
        #expect(stored.nutrition.calories == 63)
        #expect(stored.label == "Skyr")
    }

    @Test func `Day summary lists four meals and totals`() {
        let entries = [
            DiaryEntry(date: Date(), mealType: .lunch, source: .food(id: UUID(), portionID: nil), quantity: 100, unit: "g", nutrition: .init(calories: 400, protein: 10, carbs: 50, fat: 10), label: "A"),
            DiaryEntry(date: Date(), mealType: .lunch, source: .food(id: UUID(), portionID: nil), quantity: 100, unit: "g", nutrition: .init(calories: 200, protein: 5, carbs: 20, fat: 5), label: "B"),
        ]
        let summary = DaySummary(entries: entries, goal: 1600, burned: 100)
        #expect(summary.meals.map(\.type) == MealType.allCases)
        #expect(summary.meals[1].calories == 600)
        #expect(summary.net == 500)
        #expect(summary.remaining == 1100)
        #expect(!summary.isOver)
    }

    @Test func `Suggested meal follows the hour`() {
        let calendar = Calendar(identifier: .gregorian)
        func at(_ hour: Int) -> Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: hour))! }
        #expect(MealType.suggested(at: at(8), calendar: calendar) == .breakfast)
        #expect(MealType.suggested(at: at(12), calendar: calendar) == .lunch)
        #expect(MealType.suggested(at: at(16), calendar: calendar) == .snack)
        #expect(MealType.suggested(at: at(20), calendar: calendar) == .dinner)
    }

    @Test func `Snapshot builds meals, macros and week from stored entries`() {
        let profile = UserProfile(
            name: "Ana", dailyCalorieGoal: 1600, proteinGoal: 100, carbGoal: 160, fatGoal: 60,
            startWeight: 70, currentWeight: 70, targetWeight: 65, sex: .female, age: 30, height: 165, activityLevel: .light
        )
        let entry = DiaryEntry(
            date: Date(), mealType: .breakfast, source: .food(id: UUID(), portionID: nil), quantity: 100, unit: "g",
            nutrition: .init(calories: 320, protein: 20, carbs: 30, fat: 8), label: "Skyr"
        )
        let monday = weekBoundaries(containing: Date()).start
        let week = [DayTotal(date: monday, consumed: calculateConsumedNutrition([entry]), burned: 0)]
        let snapshot = TodaySnapshot(profile: profile, date: Date(), entries: [entry], weekTotals: week)
        #expect(snapshot.consumed == 320)
        #expect(snapshot.remaining == 1280)
        #expect(snapshot.meals.first?.detail == "Skyr")
        #expect(snapshot.meals.last?.kcal == nil)
        #expect(snapshot.weekDays[0] == 320)
        #expect(snapshot.weekConsumed == 320)
        #expect(snapshot.weekBudget == 11_200)
    }

    // MARK: Sprint 4: copy (F15)

    private func line(_ label: String, meal: MealType, on date: Date, calories: Double = 100) -> DiaryEntry {
        DiaryEntry(
            date: date, mealType: meal, source: .food(id: UUID(), portionID: nil), quantity: 100, unit: "g",
            nutrition: .init(calories: calories, protein: 1, carbs: 1, fat: 1), label: label
        )
    }

    @Test func `Copying a day keeps meals and frozen values (F15, RM16)`() throws {
        let env = AppEnvironment.preview()
        let today = Date()
        let yesterday = env.dayBefore(today)
        _ = try env.diary.create(line("Porridge", meal: .breakfast, on: yesterday, calories: 300))
        _ = try env.diary.create(line("Pâtes", meal: .dinner, on: yesterday, calories: 600))

        let copied = try env.copyEntries(from: yesterday, to: today)

        #expect(copied == 2)
        let entries = try env.diary.entries(on: today)
        #expect(Set(entries.map(\.label)) == ["Porridge", "Pâtes"])
        #expect(entries.first { $0.label == "Pâtes" }?.mealType == .dinner)
        #expect(entries.first { $0.label == "Pâtes" }?.nutrition.calories == 600)
        // The source day is untouched.
        #expect(try env.diary.entries(on: yesterday).count == 2)
    }

    @Test func `Copying one meal leaves the others behind`() throws {
        let env = AppEnvironment.preview()
        let today = Date()
        let yesterday = env.dayBefore(today)
        _ = try env.diary.create(line("Porridge", meal: .breakfast, on: yesterday))
        _ = try env.diary.create(line("Pâtes", meal: .dinner, on: yesterday))

        #expect(try env.copyEntries(from: yesterday, meal: .dinner, to: today) == 1)
        #expect(try env.diary.entries(on: today).map(\.label) == ["Pâtes"])
    }

    @Test func `Copying an empty day does nothing`() throws {
        let env = AppEnvironment.preview()
        #expect(try env.copyEntries(from: env.dayBefore(Date()), to: Date()) == 0)
    }
}
