import Domain
import Foundation

extension AppEnvironment {
    /// Day totals (eaten, burned) for `days` consecutive days from the day containing `start`.
    func dayTotals(from start: Date, days: Int, calendar: Calendar = .current) throws(DomainError) -> [DayTotal] {
        let first = calendar.startOfDay(for: start)
        let end = calendar.date(byAdding: .day, value: days, to: first) ?? first
        return buildDayTotals(
            start: first, days: days,
            diary: try diary.entries(from: first, to: end),
            activities: try activities.entries(from: first, to: end),
            calendar: calendar
        )
    }

    /// Monday-to-Sunday figures of the week containing `date` (RM12), nil without a profile.
    func weeklyStats(containing date: Date, calendar: Calendar = .current) -> WeeklyStats? {
        guard let goal = profile?.dailyCalorieGoal else { return nil }
        let start = weekBoundaries(containing: date, calendar: calendar).start
        guard let totals = try? dayTotals(from: start, days: 7, calendar: calendar) else { return nil }
        return WeeklyStats(days: totals, dailyGoal: goal, today: date, calendar: calendar)
    }

    /// The last `count` weeks ending with the one containing `date`, oldest first.
    func recentWeeklyStats(count: Int, endingWith date: Date, calendar: Calendar = .current) -> [WeeklyStats] {
        guard count > 0, let goal = profile?.dailyCalorieGoal else { return [] }
        let currentStart = weekBoundaries(containing: date, calendar: calendar).start
        guard let first = calendar.date(byAdding: .day, value: -7 * (count - 1), to: currentStart),
              let totals = try? dayTotals(from: first, days: 7 * count, calendar: calendar)
        else { return [] }
        return (0..<count).map { week in
            WeeklyStats(days: Array(totals[(week * 7)..<(week * 7 + 7)]), dailyGoal: goal, today: date, calendar: calendar)
        }
    }
}
