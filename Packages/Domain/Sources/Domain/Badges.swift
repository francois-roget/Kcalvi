import Foundation

public enum BadgeType: String, Sendable, Codable, CaseIterable {
    case dailyGoalMet = "DAILY_GOAL_MET"
    case weeklyBudgetRespected = "WEEKLY_BUDGET_RESPECTED"
}

// RM13: a badge is never more favorable for a consumption far below the goal than for one
// within the target, so the condition excludes under-shooting via `minRatio`, not just an
// upper bound.
private let minRatio = 0.9
private let maxRatio = 1.0

private func isWithinTarget(_ value: Double, target: Double) -> Bool {
    value >= target * minRatio && value <= target * maxRatio
}

public func evaluateDailyBadges(dailyGoal: Double, netCalories: Double) -> [BadgeType] {
    isWithinTarget(netCalories, target: dailyGoal) ? [.dailyGoalMet] : []
}

public func evaluateWeeklyBadges(weeklyBudget: Double, weeklyNetConsumption: Double) -> [BadgeType] {
    isWithinTarget(weeklyNetConsumption, target: weeklyBudget) ? [.weeklyBudgetRespected] : []
}
