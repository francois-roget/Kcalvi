import Foundation

public enum BadgeType: String, Sendable, Codable, CaseIterable, Identifiable {
    case dailyGoalMet = "DAILY_GOAL_MET"
    case spotOn = "SPOT_ON"
    case journalComplete = "JOURNAL_COMPLETE"
    case activeDay = "ACTIVE_DAY"
    case weeklyBudgetRespected = "WEEKLY_BUDGET_RESPECTED"
    case perfectWeek = "PERFECT_WEEK"

    public var id: String { rawValue }

    public var isWeekly: Bool { self == .weeklyBudgetRespected || self == .perfectWeek }
}

// RM13: a badge is never more favorable for a consumption far below the goal than for one
// within the target, so the condition excludes under-shooting via `minRatio`, not just an
// upper bound.
private let minRatio = 0.9
private let maxRatio = 1.0
/// "Pile dans le mille" (F21): 98 % to 100 % of the goal.
private let spotOnMinRatio = 0.98

private func isWithinTarget(_ value: Double, target: Double, from minimum: Double = minRatio) -> Bool {
    value >= target * minimum && value <= target * maxRatio
}

public func evaluateDailyBadges(dailyGoal: Double, netCalories: Double) -> [BadgeType] {
    isWithinTarget(netCalories, target: dailyGoal) ? [.dailyGoalMet] : []
}

public func evaluateWeeklyBadges(weeklyBudget: Double, weeklyNetConsumption: Double) -> [BadgeType] {
    isWithinTarget(weeklyNetConsumption, target: weeklyBudget) ? [.weeklyBudgetRespected] : []
}

/// All badges of one day (F21). Nothing is earned on a day where nothing was eaten, so burning
/// calories alone never counts as "in the target".
public func evaluateDailyBadges(dailyGoal: Double, day: DayTotal, mealsLogged: Set<MealType>) -> [BadgeType] {
    guard day.isLogged else { return [] }
    var earned = evaluateDailyBadges(dailyGoal: dailyGoal, netCalories: day.net)
    if isWithinTarget(day.net, target: dailyGoal, from: spotOnMinRatio) { earned.append(.spotOn) }
    // Regularity is rewarded for itself (RM13): every meal encoded, whatever the total.
    if Set(MealType.allCases).isSubset(of: mealsLogged) { earned.append(.journalComplete) }
    if day.burned > 0, earned.contains(.dailyGoalMet) { earned.append(.activeDay) }
    return earned
}

/// A badge to hold for a period: one day (`periodStart == periodEnd`) or a Monday-to-Sunday week.
public struct EarnedBadge: Sendable, Hashable {
    public var type: BadgeType
    public var periodStart: Date
    public var periodEnd: Date

    public init(type: BadgeType, periodStart: Date, periodEnd: Date) {
        self.type = type
        self.periodStart = periodStart
        self.periodEnd = periodEnd
    }
}

/// Every badge the data of one week currently earns (F21, F22). `mealsByDay` is keyed by start of
/// day. Weekly badges need a finished week: halfway through, a total under the budget says nothing.
public func evaluateBadges(
    week: WeeklyStats, mealsByDay: [Date: Set<MealType>], weekIsComplete: Bool
) -> [EarnedBadge] {
    var earned: [EarnedBadge] = []
    var daysInTarget = 0
    for day in week.days {
        let types = evaluateDailyBadges(dailyGoal: week.dailyGoal, day: day, mealsLogged: mealsByDay[day.date] ?? [])
        if types.contains(.dailyGoalMet) { daysInTarget += 1 }
        earned += types.map { EarnedBadge(type: $0, periodStart: day.date, periodEnd: day.date) }
    }
    guard weekIsComplete, let first = week.days.first?.date, let last = week.days.last?.date else { return earned }
    var weekly = evaluateWeeklyBadges(weeklyBudget: week.budget, weeklyNetConsumption: week.totalNet)
    // Secondary to the weekly badge (F22): one day over the goal never defines the week.
    if week.days.count == 7, daysInTarget == 7 { weekly.append(.perfectWeek) }
    earned += weekly.map { EarnedBadge(type: $0, periodStart: first, periodEnd: last) }
    return earned
}
