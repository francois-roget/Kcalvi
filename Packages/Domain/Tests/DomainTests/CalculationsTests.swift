import Foundation
import Testing
@testable import Domain

struct NutritionTests {
    @Test func `RM02 scales nutrition linearly with quantity`() {
        let result = calculateProportionalNutrition(food: rice, quantity: 200)
        #expect(isClose(result, NutritionValues(calories: 260, protein: 5.4, carbs: 56, fat: 0.6)))
    }

    @Test func `RM02 returns zero nutrition for a zero quantity`() {
        #expect(calculateProportionalNutrition(food: rice, quantity: 0) == .zero)
    }

    @Test func `Converts a portion count into a reference-unit quantity`() {
        let egg = FoodPortion(foodID: rice.id, label: "1 oeuf", quantity: 60, unit: "unit", position: 0)
        #expect(convertPortionToReferenceQuantity(portion: egg, count: 2) == 120)
    }

    @Test func `Converting zero portions gives zero`() {
        let pot = FoodPortion(foodID: rice.id, label: "1 pot", quantity: 150, unit: "g", position: 0)
        #expect(convertPortionToReferenceQuantity(portion: pot, count: 0) == 0)
    }

    @Test func `RM03 sums ingredient nutrition into recipe totals`() {
        let recipeID = UUID()
        let ingredients = [
            (RecipeIngredient(recipeID: recipeID, foodID: rice.id, quantity: 200, unit: "g"), rice),
            (RecipeIngredient(recipeID: recipeID, foodID: rice.id, quantity: 100, unit: "g"), rice),
        ]
        let totals = calculateRecipeTotals(ingredients: ingredients)
        #expect(isClose(totals, NutritionValues(calories: 390, protein: 8.1, carbs: 84, fat: 0.9)))
    }

    @Test func `F09 divides recipe totals by servings`() {
        let totals = NutritionValues(calories: 1000, protein: 50, carbs: 120, fat: 40)
        let portion = calculatePortionNutrition(recipeTotals: totals, servings: 4)
        #expect(portion == NutritionValues(calories: 250, protein: 12.5, carbs: 30, fat: 10))
    }
}

struct MultiplyNutritionTests {
    let perPortion = NutritionValues(calories: 250, protein: 12.5, carbs: 30, fat: 8.4)

    @Test func `Scales per-portion values by the portions consumed`() {
        let result = multiplyNutrition(perPortion, factor: 2)
        #expect(isClose(result, NutritionValues(calories: 500, protein: 25, carbs: 60, fat: 16.8)))
    }

    @Test func `Handles a fractional factor`() {
        let result = multiplyNutrition(perPortion, factor: 0.5)
        #expect(isClose(result, NutritionValues(calories: 125, protein: 6.25, carbs: 15, fat: 4.2)))
    }

    @Test func `Returns zeroes at factor 0 instead of infinity`() {
        #expect(multiplyNutrition(perPortion, factor: 0) == .zero)
    }

    @Test func `Is the inverse of calculatePortionNutrition`() {
        let totals = NutritionValues(calories: 1000, protein: 50, carbs: 120, fat: 33.6)
        let roundTrip = multiplyNutrition(calculatePortionNutrition(recipeTotals: totals, servings: 4), factor: 4)
        #expect(isClose(roundTrip, totals))
    }
}

struct DailyBalanceTests {
    let entries = [
        diaryEntry(NutritionValues(calories: 250, protein: 12.5, carbs: 30, fat: 8.4)),
        diaryEntry(NutritionValues(calories: 150, protein: 7.5, carbs: 10, fat: 3.6)),
    ]

    @Test func `Sums all four values across the day`() {
        #expect(isClose(calculateConsumedNutrition(entries), NutritionValues(calories: 400, protein: 20, carbs: 40, fat: 12)))
    }

    @Test func `Returns zeroes for an empty day`() {
        #expect(calculateConsumedNutrition([]) == .zero)
    }

    @Test func `RM04 consumed calories are the calories of consumed nutrition`() {
        #expect(calculateConsumedCalories(entries) == calculateConsumedNutrition(entries).calories)
    }

    @Test func `RM05 sums burned calories`() {
        let activities = [ActivityEntry(date: .now, name: "Run", durationMinutes: 20, caloriesBurned: 200)]
        #expect(calculateBurnedCalories(activities) == 200)
    }

    @Test func `RM06 and RM07 derive net and remaining calories`() {
        let net = calculateNetCalories(consumed: 800, burned: 200)
        #expect(net == 600)
        #expect(calculateRemainingCalories(goal: 2000, net: net) == 1400)
    }

    @Test func `Over goal only strictly above the goal`() {
        #expect(isOverGoal(net: 2001, goal: 2000))
        #expect(!isOverGoal(net: 2000, goal: 2000))
    }
}

struct WeeklyBudgetTests {
    @Test func `RM09 weekly budget is seven daily goals`() {
        #expect(calculateWeeklyBudget(dailyGoal: 2000) == 14000)
    }

    @Test func `RM10 and RM11 sum daily nets and derive the remaining budget`() {
        let weeklyNet = calculateWeeklyNetConsumption(dailyNets: [1800, 2200, 1900])
        #expect(weeklyNet == 5900)
        #expect(calculateRemainingWeeklyBudget(budget: 14000, consumed: weeklyNet) == 8100)
    }

    @Test func `RM12 resolves Monday to Sunday for a mid-week date`() throws {
        let calendar = Calendar(identifier: .gregorian)
        let wednesday = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 19, hour: 12)))
        let (start, end) = weekBoundaries(containing: wednesday, calendar: calendar)
        #expect(calendar.component(.weekday, from: start) == 2)
        #expect(calendar.component(.weekday, from: end) == 1)
        #expect(calendar.component(.day, from: start) == 17)
        #expect(calendar.component(.day, from: end) == 23)
    }

    @Test func `RM12 puts a Sunday in the week that started the previous Monday`() throws {
        let calendar = Calendar(identifier: .gregorian)
        let sunday = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 23, hour: 20)))
        let (start, _) = weekBoundaries(containing: sunday, calendar: calendar)
        #expect(calendar.component(.day, from: start) == 17)
    }
}

struct OnboardingCalculationTests {
    @Test func `BMR adds the male offset`() {
        #expect(calculateBMR(sex: .male, weightKg: 80, heightCm: 180, age: 30) == 1780)
    }

    @Test func `BMR subtracts the female offset`() {
        #expect(calculateBMR(sex: .female, weightKg: 65, heightCm: 165, age: 28) == 1380.25)
    }

    @Test func `TDEE applies the activity multiplier`() {
        #expect(calculateTDEE(bmr: 1780, activityLevel: .light) == 2447.5)
    }

    @Test func `Daily deficit converts a weekly rate at 7700 kcal per kg`() {
        #expect(calculateDailyDeficit(weeklyRateKg: 0.25) == 275)
        #expect(calculateDailyDeficit(weeklyRateKg: 0.5) == 550)
        #expect(calculateDailyDeficit(weeklyRateKg: 0.75) == 825)
    }

    @Test func `Calorie goal subtracts the deficit from the TDEE`() {
        #expect(calculateDailyCalorieGoal(tdee: 2447.5, deficit: 550) == 1898)
    }

    @Test func `Calorie goal is clamped to the 1200 kcal floor`() {
        #expect(calculateDailyCalorieGoal(tdee: 1000, deficit: 500) == 1200)
    }

    @Test func `Suggested macros derive from the goal and body weight`() {
        let macros = calculateSuggestedMacros(dailyCalorieGoal: 1898, currentWeightKg: 80)
        #expect(macros == NutritionValues(calories: 1898, protein: 130, carbs: 220, fat: 55))
    }
}

@Suite struct DiaryEntryDuplicationTests {
    @Test func duplicateKeepsFrozenValuesWithNewIdentity() {
        let original = DiaryEntry(
            date: Date(timeIntervalSince1970: 0), mealType: .dinner, source: .recipe(id: UUID()), quantity: 2,
            unit: "portion", nutrition: NutritionValues(calories: 500, protein: 30, carbs: 50, fat: 15), label: "Bowl"
        )
        let target = Date(timeIntervalSince1970: 86_400 * 3)
        let copy = original.duplicated(on: target)

        #expect(copy.id != original.id)
        #expect(copy.date == target)
        #expect(copy.mealType == .dinner)
        #expect(copy.source == original.source)
        #expect(copy.quantity == 2 && copy.unit == "portion" && copy.label == "Bowl")
        #expect(copy.nutrition == original.nutrition)
    }

    @Test func duplicateCanChangeMeal() {
        #expect(diaryEntry(NutritionValues(calories: 1, protein: 0, carbs: 0, fat: 0)).duplicated(on: .now, meal: .snack).mealType == .snack)
    }
}

@Suite struct DiaryEntryResizeTests {
    private let entry = DiaryEntry(
        date: Date(timeIntervalSince1970: 0), mealType: .lunch, source: .food(id: UUID(), portionID: nil), quantity: 100,
        unit: "g", nutrition: NutritionValues(calories: 200, protein: 10, carbs: 30, fat: 4), label: "Riz"
    )

    @Test func `Nutrition scales with the new quantity and the identity is kept`() throws {
        let edited = try #require(entry.resized(quantity: 150))
        #expect(edited.id == entry.id && edited.source == entry.source && edited.date == entry.date)
        #expect(edited.quantity == 150)
        #expect(edited.nutrition == NutritionValues(calories: 300, protein: 15, carbs: 45, fat: 6))
    }

    @Test func `The meal can change without touching the amounts`() throws {
        let edited = try #require(entry.resized(quantity: 100, meal: .dinner))
        #expect(edited.mealType == .dinner)
        #expect(edited.nutrition == entry.nutrition)
    }

    @Test func `A quantity that is not positive is refused`() {
        #expect(entry.resized(quantity: 0) == nil)
        #expect(entry.resized(quantity: -5) == nil)
    }
}

@Suite struct ActivityEstimateTests {
    @Test func `Estimate multiplies the per-minute rate by the duration`() {
        #expect(isClose(estimateCaloriesBurned(kind: .walking, minutes: 30), 141))
        #expect(isClose(estimateCaloriesBurned(kind: .running, minutes: 60), 630))
        #expect(isClose(estimateCaloriesBurned(kind: .other, minutes: 15), 75))
    }

    @Test func `A negative duration never yields negative calories`() {
        #expect(estimateCaloriesBurned(kind: .cycling, minutes: -10) == 0)
    }

    @Test func `Every kind has a positive rate`() {
        #expect(ActivityKind.allCases.allSatisfy { $0.kcalPerMinute > 0 })
    }
}
