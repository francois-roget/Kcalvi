import Domain
import Foundation
import Testing
@testable import Kcalvi

@MainActor
struct BadgesAppTests {
    private func environment(goal: Double = 1600) -> AppEnvironment {
        AppEnvironment.preview(profile: UserProfile(
            name: "A", dailyCalorieGoal: goal, proteinGoal: 100, carbGoal: 160, fatGoal: 60,
            startWeight: 70, currentWeight: 70, targetWeight: 65, sex: .female, age: 30, height: 165, activityLevel: .light
        ))
    }

    private func line(_ kcal: Double, meal: MealType = .lunch, on date: Date = Date()) -> DiaryEntry {
        DiaryEntry(
            date: date, mealType: meal, source: .food(id: UUID(), portionID: nil), quantity: 1, unit: "x",
            nutrition: .init(calories: kcal, protein: 0, carbs: 0, fat: 0), label: "x"
        )
    }

    @Test func `A diary write earns a badge and reports it`() throws {
        let env = environment()
        _ = try env.diary.create(line(1500))
        #expect(try env.badges.all().map(\.type) == [.dailyGoalMet])
        #expect(env.lastEarned.map(\.type) == [.dailyGoalMet])
    }

    @Test func `Going over the goal later in the day withdraws the badge`() throws {
        let env = environment()
        _ = try env.diary.create(line(1500))
        _ = try env.diary.create(line(400, meal: .dinner))
        #expect(try env.badges.all().isEmpty)
    }

    @Test func `Deleting the entry that earned it withdraws the badge`() throws {
        let env = environment()
        let entry = try env.diary.create(line(1500))
        try env.diary.delete(entry.id)
        #expect(try env.badges.all().isEmpty)
    }

    @Test func `An activity write can earn the active-day badge`() throws {
        let env = environment()
        _ = try env.diary.create(line(1700))  // 106 %: over the goal, no badge yet
        #expect(try env.badges.all().isEmpty)
        _ = try env.activities.create(ActivityEntry(date: Date(), name: "Marche", durationMinutes: 30, caloriesBurned: 200))
        #expect(Set(try env.badges.all().map(\.type)) == [.dailyGoalMet, .activeDay])
    }

    @Test func `Nothing is awarded before a profile exists`() throws {
        let env = AppEnvironment.preview()
        _ = try env.diary.create(line(1500))
        #expect(try env.badges.all().isEmpty)
    }

    @Test func `The streak counts encoded days and keeps yesterday's run before the first meal`() throws {
        let env = environment()
        let today = Date()
        _ = try env.diary.create(line(300, on: env.dayBefore(today, days: 2)))
        _ = try env.diary.create(line(300, on: env.dayBefore(today)))
        #expect(env.currentStreak() == Streak(current: 2, best: 2))
        _ = try env.diary.create(line(300, on: today))
        #expect(env.currentStreak() == Streak(current: 3, best: 3))
    }

    @Test func `The Today snapshot carries the streak and an encouragement`() {
        let profile = UserProfile(
            name: "A", dailyCalorieGoal: 1600, proteinGoal: 100, carbGoal: 160, fatGoal: 60,
            startWeight: 70, currentWeight: 70, targetWeight: 65, sex: .female, age: 30, height: 165, activityLevel: .light
        )
        let entry = line(1500)
        let start = weekBoundaries(containing: Date()).start
        let week = (0..<7).map { offset -> DayTotal in
            let date = Calendar.current.date(byAdding: .day, value: offset, to: start) ?? start
            return DayTotal(date: date, consumed: Calendar.current.isDateInToday(date) ? calculateConsumedNutrition([entry]) : .zero)
        }
        let snapshot = TodaySnapshot(profile: profile, date: Date(), entries: [entry], weekTotals: week, streakDays: 4)
        #expect(snapshot.streakDays == 4)
        #expect(snapshot.encouragement == .dayInTarget)
    }
}
