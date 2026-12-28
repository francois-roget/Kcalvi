import Foundation

/// A supportive message for the day (F24). Never framed as a failure (RM08).
public enum Encouragement: Sendable, Equatable {
    /// Net calories within the target.
    case dayInTarget
    /// Above the goal today, with budget still left this week.
    case dayAboveButWeekHolds(remainingWeekly: Double)
}

/// The message to show for `day`, or nil when there is nothing useful to say (nothing logged yet,
/// or a day still under its goal).
public func encouragement(day: DayTotal, dailyGoal: Double, week: WeeklyStats) -> Encouragement? {
    guard day.isLogged else { return nil }
    if evaluateDailyBadges(dailyGoal: dailyGoal, netCalories: day.net).contains(.dailyGoalMet) {
        return .dayInTarget
    }
    if day.net > dailyGoal, week.remaining > 0 {
        return .dayAboveButWeekHolds(remainingWeekly: week.remaining)
    }
    return nil
}
