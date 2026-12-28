import Domain
import Foundation
import Testing
@testable import Kcalvi

@MainActor
struct GoalsModelTests {
    private func profile(goal: Double = 1898, current: Double = 80) -> UserProfile {
        let macros = calculateSuggestedMacros(dailyCalorieGoal: goal, currentWeightKg: current)
        return UserProfile(
            name: "A", dailyCalorieGoal: goal, proteinGoal: macros.protein, carbGoal: macros.carbs, fatGoal: macros.fat,
            startWeight: 80, currentWeight: current, targetWeight: 72, sex: .male, age: 30, height: 180, activityLevel: .light
        )
    }

    @Test func `A profile with suggested macros opens in automatic mode, else manual`() {
        #expect(GoalsModel(profile: profile()).mode == .automatic)
        var custom = profile()
        custom.proteinGoal += 10
        #expect(GoalsModel(profile: custom).mode == .manual)
    }

    @Test func `In automatic mode macros follow the goal`() {
        let model = GoalsModel(profile: profile())
        let before = model.carbs
        model.adjustGoal(steps: 2)
        #expect(model.dailyGoal == 1998)
        #expect(model.carbs > before)
    }

    @Test func `In manual mode macros are edited by hand and the goal leaves them alone`() {
        let model = GoalsModel(profile: profile())
        model.mode = .manual
        let protein = model.protein
        model.adjustMacro(.protein, by: 5)
        model.adjustGoal(steps: 2)
        #expect(model.protein == protein + 5)
        // Back to automatic: suggested values return.
        model.mode = .automatic
        #expect(model.protein == calculateSuggestedMacros(dailyCalorieGoal: 1998, currentWeightKg: 80).protein)
    }

    @Test func `Macros cannot be edited in automatic mode and never go below zero`() {
        let model = GoalsModel(profile: profile())
        let protein = model.protein
        model.adjustMacro(.protein, by: 5)
        #expect(model.protein == protein)
        model.mode = .manual
        for _ in 0..<100 { model.adjustMacro(.fat, by: -5) }
        #expect(model.fat == 0)
    }

    @Test func `Recalculating after losing weight lowers the goal`() {
        let model = GoalsModel(profile: profile(goal: 1898, current: 76))
        model.recalculate()
        #expect(model.dailyGoal < 1898)
    }

    @Test func `Pace and date come from the goal against maintenance`() throws {
        let model = GoalsModel(profile: profile(goal: 1898))
        #expect(abs(model.weeklyRate - 0.5) < 0.001)
        // 8 kg to lose at 0.5 kg/week: 16 weeks.
        let date = try #require(model.estimatedDate)
        let weeks = Calendar.current.dateComponents([.day], from: Date(), to: date).day ?? 0
        #expect((110...113).contains(weeks))
        model.adjustTargetWeight(by: 10)  // target above current while in deficit
        #expect(model.estimatedDate == nil)
    }

    @Test func `Nothing to save until something changes`() {
        let model = GoalsModel(profile: profile())
        #expect(!model.hasChanges)
        model.adjustGoal(steps: 1)
        #expect(model.hasChanges)
        model.adjustGoal(steps: -1)
        #expect(!model.hasChanges)
    }

    @Test func `An out-of-range target weight is rejected and nothing is written`() throws {
        let env = AppEnvironment.preview(profile: profile())
        let model = GoalsModel(profile: try #require(try env.profiles.current()))
        model.adjustTargetWeight(by: -60)
        #expect(!model.save(using: env.profiles))
        #expect(model.error != nil)
        #expect(try env.profiles.current()?.targetWeight == 72)
    }

    @Test func `Saving writes goal, macros and target`() throws {
        let env = AppEnvironment.preview(profile: profile())
        let model = GoalsModel(profile: try #require(try env.profiles.current()))
        model.adjustGoal(steps: -2)
        model.adjustTargetWeight(by: -2)
        #expect(model.save(using: env.profiles))
        let saved = try #require(try env.profiles.current())
        #expect(saved.dailyCalorieGoal == 1798)
        #expect(saved.targetWeight == 70)
        #expect(saved.carbGoal == model.carbs)
    }
}

@MainActor
struct SettingsEnvironmentTests {
    private func environment() -> AppEnvironment {
        AppEnvironment.preview(profile: UserProfile(
            name: "A", dailyCalorieGoal: 1600, proteinGoal: 100, carbGoal: 160, fatGoal: 60,
            startWeight: 70, currentWeight: 70, targetWeight: 65, sex: .female, age: 30, height: 165, activityLevel: .light
        ))
    }

    @Test func `Quick successive goal taps all count`() throws {
        let env = environment()
        try env.adjustDailyGoal(steps: 1)
        try env.adjustDailyGoal(steps: 1)
        try env.adjustDailyGoal(steps: -1)
        #expect(try env.profiles.current()?.dailyCalorieGoal == 1650)
    }

    @Test func `The settings stepper moves automatic macros with the goal`() throws {
        let macros = calculateSuggestedMacros(dailyCalorieGoal: 1900, currentWeightKg: 80)
        let env = AppEnvironment.preview(profile: UserProfile(
            name: "A", dailyCalorieGoal: 1900, proteinGoal: macros.protein, carbGoal: macros.carbs, fatGoal: macros.fat,
            startWeight: 80, currentWeight: 80, targetWeight: 72, sex: .male, age: 30, height: 180, activityLevel: .light
        ))
        try env.adjustDailyGoal(steps: 2)  // 2 000
        let after = calculateSuggestedMacros(dailyCalorieGoal: 2000, currentWeightKg: 80)
        let stored = try #require(try env.profiles.current())
        #expect(stored.dailyCalorieGoal == 2000)
        #expect(stored.carbGoal == after.carbs && stored.carbGoal > macros.carbs)
        #expect(stored.proteinGoal == after.protein && stored.fatGoal == after.fat)
    }

    @Test func `The settings stepper leaves hand-set macros alone`() throws {
        let env = environment()  // 160 g of carbs is not what the formula gives for 1 600 kcal
        try env.adjustDailyGoal(steps: 2)
        let stored = try #require(try env.profiles.current())
        #expect(stored.dailyCalorieGoal == 1700)
        #expect(stored.proteinGoal == 100 && stored.carbGoal == 160 && stored.fatGoal == 60)
    }

    @Test func `The goal stops at its bounds`() throws {
        let env = environment()
        for _ in 0..<30 { try env.adjustDailyGoal(steps: -1) }
        #expect(try env.profiles.current()?.dailyCalorieGoal == 1200)
    }

    @Test func `A goal change refreshes the badges of the week`() throws {
        let env = environment()
        _ = try env.diary.create(DiaryEntry(
            date: Date(), mealType: .lunch, source: .food(id: UUID(), portionID: nil), quantity: 1, unit: "x",
            nutrition: .init(calories: 1500, protein: 0, carbs: 0, fat: 0), label: "x"
        ))
        #expect(try env.badges.all().map(\.type) == [.dailyGoalMet])
        for _ in 0..<4 { try env.adjustDailyGoal(steps: 1) }  // 1 800: 1 500 is now 83 %
        #expect(try env.badges.all().isEmpty)
    }

    @Test func `Erasing everything removes the profile and the data`() throws {
        let env = environment()
        _ = try env.weights.create(WeightEntry(date: Date(), weight: 70))
        _ = try env.activities.create(ActivityEntry(date: Date(), name: "Marche", durationMinutes: 20, caloriesBurned: 80))
        try env.eraseAllData()
        #expect(try env.profiles.current() == nil)
        #expect(try env.weights.all().isEmpty)
        #expect(try env.badges.all().isEmpty)
        #expect(env.lastEarned.isEmpty)
    }
}
