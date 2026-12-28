import Foundation
import Testing
@testable import Domain

struct GoalsTests {
    private func profile(goal: Double, start: Double = 80, current: Double = 80) -> UserProfile {
        UserProfile(
            name: "A", dailyCalorieGoal: goal, proteinGoal: 100, carbGoal: 200, fatGoal: 60,
            startWeight: start, currentWeight: current, targetWeight: 72, sex: .male, age: 30, height: 180,
            activityLevel: .light
        )
    }

    @Test func `The goal moves by 50 kcal steps and stays within bounds`() {
        #expect(adjustedDailyGoal(1600, steps: 1) == 1650)
        #expect(adjustedDailyGoal(1600, steps: -2) == 1500)
        #expect(adjustedDailyGoal(1200, steps: -1) == 1200)
        #expect(adjustedDailyGoal(5000, steps: 1) == 5000)
    }

    @Test func `Energy shares add up to one`() {
        let share = macroEnergyShare(NutritionValues(calories: 2000, protein: 125, carbs: 250, fat: 55))
        #expect(abs(share.protein + share.carbs + share.fat - 1) < 1e-9)
        #expect(macroEnergyShare(.zero).protein == 0)
    }

    @Test func `A deficit of 550 kcal a day is half a kilo a week`() {
        #expect(abs(impliedWeeklyRate(maintenance: 2200, dailyGoal: 1650) - 0.5) < 1e-9)
        #expect(impliedWeeklyRate(maintenance: 2200, dailyGoal: 2400) < 0)
    }

    @Test func `Weeks to target need a pace in the right direction`() throws {
        #expect(try #require(weeksToTarget(current: 80, target: 72, weeklyRate: 0.5)) == 16)
        #expect(weeksToTarget(current: 80, target: 72, weeklyRate: 0) == nil)
        #expect(weeksToTarget(current: 80, target: 72, weeklyRate: -0.5) == nil)  // surplus while losing
        #expect(try #require(weeksToTarget(current: 70, target: 73, weeklyRate: -0.5)) == 6)  // gaining on purpose
        #expect(weeksToTarget(current: 72, target: 72, weeklyRate: 0) == 0)
    }

    @Test func `Recalculating after losing weight lowers maintenance, keeping the pace`() {
        // 80 kg, 180 cm, 30 y, light: BMR 1 780, maintenance 2 448. A 0.5 kg/week pace removes 550.
        let original = recalculatedDailyGoal(for: profile(goal: 1898))
        #expect(original == 1898)
        let lighter = recalculatedDailyGoal(for: profile(goal: 1898, start: 80, current: 76))
        #expect(lighter < 1898)
    }

    @Test func `A manual goal snaps back to the nearest offered pace`() {
        // 1 950 is a 0.45 kg/week deficit: the nearest offered pace is 0.5.
        #expect(recalculatedDailyGoal(for: profile(goal: 1950)) == 1898)
    }
}

struct SuggestedMacrosFlagTests {
    private func profile(carbs: Double) -> UserProfile {
        let macros = calculateSuggestedMacros(dailyCalorieGoal: 1900, currentWeightKg: 80)
        return UserProfile(
            name: "A", dailyCalorieGoal: 1900, proteinGoal: macros.protein, carbGoal: carbs, fatGoal: macros.fat,
            startWeight: 80, currentWeight: 80, targetWeight: 72, sex: .male, age: 30, height: 180, activityLevel: .light
        )
    }

    @Test func `Suggested macros are recognised, hand-set ones are not`() {
        let suggested = calculateSuggestedMacros(dailyCalorieGoal: 1900, currentWeightKg: 80).carbs
        #expect(profile(carbs: suggested).hasSuggestedMacros)
        #expect(!profile(carbs: suggested + 5).hasSuggestedMacros)
    }
}
