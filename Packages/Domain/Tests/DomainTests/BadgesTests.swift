import Foundation
import Testing
@testable import Domain

struct BadgesTests {
    @Test func `Daily badge is earned within 90 to 100 percent of the goal`() {
        #expect(evaluateDailyBadges(dailyGoal: 2000, netCalories: 1800) == [.dailyGoalMet])
        #expect(evaluateDailyBadges(dailyGoal: 2000, netCalories: 2000) == [.dailyGoalMet])
    }

    @Test func `RM13 never rewards excessive under-consumption`() {
        #expect(evaluateDailyBadges(dailyGoal: 2000, netCalories: 800).isEmpty)
        #expect(evaluateDailyBadges(dailyGoal: 2000, netCalories: 1799).isEmpty)
        #expect(evaluateWeeklyBadges(weeklyBudget: 14000, weeklyNetConsumption: 5000).isEmpty)
    }

    @Test func `No badge when over the goal`() {
        #expect(evaluateDailyBadges(dailyGoal: 2000, netCalories: 2001).isEmpty)
    }

    @Test func `Weekly badge is earned when the budget is respected`() {
        #expect(evaluateWeeklyBadges(weeklyBudget: 14000, weeklyNetConsumption: 13000) == [.weeklyBudgetRespected])
    }
}

struct DailyBadgesTests {
    private func day(kcal: Double, burned: Double = 0) -> DayTotal {
        DayTotal(date: Date(timeIntervalSince1970: 0), consumed: NutritionValues(calories: kcal, protein: 0, carbs: 0, fat: 0), burned: burned)
    }

    private let allMeals = Set(MealType.allCases)

    @Test func `Spot on needs 98 to 100 percent of the goal`() {
        #expect(evaluateDailyBadges(dailyGoal: 2000, day: day(kcal: 1960), mealsLogged: []).contains(.spotOn))
        #expect(evaluateDailyBadges(dailyGoal: 2000, day: day(kcal: 2000), mealsLogged: []).contains(.spotOn))
        #expect(!evaluateDailyBadges(dailyGoal: 2000, day: day(kcal: 1900), mealsLogged: []).contains(.spotOn))
        #expect(evaluateDailyBadges(dailyGoal: 2000, day: day(kcal: 1900), mealsLogged: []).contains(.dailyGoalMet))
    }

    @Test func `RM13 gives nothing for a very low day, whatever else is encoded`() {
        let types = evaluateDailyBadges(dailyGoal: 2000, day: day(kcal: 1000), mealsLogged: [.lunch])
        #expect(types.isEmpty)
    }

    @Test func `Journal complete rewards encoding, not the total`() {
        #expect(evaluateDailyBadges(dailyGoal: 2000, day: day(kcal: 1000), mealsLogged: allMeals) == [.journalComplete])
        #expect(!evaluateDailyBadges(dailyGoal: 2000, day: day(kcal: 1800), mealsLogged: [.breakfast, .lunch, .dinner]).contains(.journalComplete))
    }

    @Test func `Active day needs an activity and the goal respected`() {
        #expect(evaluateDailyBadges(dailyGoal: 2000, day: day(kcal: 2200, burned: 300), mealsLogged: []).contains(.activeDay))
        #expect(!evaluateDailyBadges(dailyGoal: 2000, day: day(kcal: 1900), mealsLogged: []).contains(.activeDay))
        #expect(!evaluateDailyBadges(dailyGoal: 2000, day: day(kcal: 2500, burned: 300), mealsLogged: []).contains(.activeDay))
    }

    @Test func `A day where nothing was eaten earns nothing`() {
        #expect(evaluateDailyBadges(dailyGoal: 2000, day: day(kcal: 0, burned: 500), mealsLogged: allMeals).isEmpty)
    }
}

struct WeekBadgesTests {
    private let monday = Date(timeIntervalSince1970: 1_788_000_000)

    private func week(_ kcal: [Double], goal: Double = 1600) -> WeeklyStats {
        let calendar = Calendar(identifier: .gregorian)
        let days = kcal.enumerated().map { index, value in
            DayTotal(
                date: calendar.date(byAdding: .day, value: index, to: monday) ?? monday,
                consumed: NutritionValues(calories: value, protein: 0, carbs: 0, fat: 0)
            )
        }
        return WeeklyStats(days: days, dailyGoal: goal)
    }

    private func types(_ badges: [EarnedBadge]) -> Set<BadgeType> { Set(badges.map(\.type)) }

    @Test func `A week at 90 to 100 percent of the budget earns the weekly badge once complete`() {
        let stats = week([1500, 1500, 1500, 1500, 1500, 1500, 1500])
        #expect(types(evaluateBadges(week: stats, mealsByDay: [:], weekIsComplete: true)).contains(.weeklyBudgetRespected))
        #expect(!types(evaluateBadges(week: stats, mealsByDay: [:], weekIsComplete: false)).contains(.weeklyBudgetRespected))
    }

    @Test func `RM13 a week far under budget earns no weekly badge`() {
        let stats = week([800, 800, 800, 800, 800, 800, 800])
        #expect(types(evaluateBadges(week: stats, mealsByDay: [:], weekIsComplete: true)).isEmpty)
    }

    @Test func `Perfect week needs every day in the target`() {
        let perfect = week([1550, 1600, 1500, 1580, 1600, 1520, 1590])
        #expect(types(evaluateBadges(week: perfect, mealsByDay: [:], weekIsComplete: true)).contains(.perfectWeek))
        // One day over the goal: no perfect week, but the week can still be mastered.
        let oneOver = week([1550, 1700, 1500, 1580, 1600, 1520, 1590])
        let earned = types(evaluateBadges(week: oneOver, mealsByDay: [:], weekIsComplete: true))
        #expect(!earned.contains(.perfectWeek))
        #expect(earned.contains(.weeklyBudgetRespected))
    }

    @Test func `Daily badges carry a one-day period, weekly ones the whole week`() throws {
        let stats = week([1590, 0, 0, 0, 0, 0, 0])
        let earned = evaluateBadges(week: stats, mealsByDay: [:], weekIsComplete: true)
        let daily = try #require(earned.first { $0.type == .dailyGoalMet })
        #expect(daily.periodStart == daily.periodEnd && daily.periodStart == stats.days[0].date)
    }
}
