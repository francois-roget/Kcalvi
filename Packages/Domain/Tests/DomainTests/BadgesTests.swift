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
