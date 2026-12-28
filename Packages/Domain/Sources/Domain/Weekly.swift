import Foundation

/// What one local day contributes to the weekly figures: what was eaten and what was burned.
public struct DayTotal: Sendable, Equatable {
    public var date: Date
    public var consumed: NutritionValues
    public var burned: Double

    public init(date: Date, consumed: NutritionValues = .zero, burned: Double = 0) {
        self.date = date
        self.consumed = consumed
        self.burned = burned
    }

    /// RM06
    public var net: Double { calculateNetCalories(consumed: consumed.calories, burned: burned) }

    /// A day counts as logged once something was eaten: averages and gaps ignore the others,
    /// so a day left empty never drags an average down.
    public var isLogged: Bool { consumed.calories > 0 }
}

/// Totals for `days` consecutive local days starting at the day containing `start`.
public func buildDayTotals(
    start: Date, days: Int, diary: [DiaryEntry], activities: [ActivityEntry], calendar: Calendar = .current
) -> [DayTotal] {
    let first = calendar.startOfDay(for: start)
    return (0..<max(days, 0)).compactMap { offset in
        guard let day = calendar.date(byAdding: .day, value: offset, to: first) else { return nil }
        let eaten = diary.filter { calendar.isDate($0.date, inSameDayAs: day) }
        let moved = activities.filter { calendar.isDate($0.date, inSameDayAs: day) }
        return DayTotal(date: day, consumed: calculateConsumedNutrition(eaten), burned: calculateBurnedCalories(moved))
    }
}

/// Figures of one Monday-to-Sunday week (RM09 to RM12, F18 to F20, F30).
public struct WeeklyStats: Sendable, Equatable {
    public let days: [DayTotal]
    public let dailyGoal: Double
    /// Start of the day in progress, if any: it is not finished, so averages and gaps leave it out.
    private let inProgressDay: Date?

    public init(days: [DayTotal], dailyGoal: Double, today: Date? = nil, calendar: Calendar = .current) {
        self.days = days
        self.dailyGoal = dailyGoal
        inProgressDay = today.map { calendar.startOfDay(for: $0) }
    }

    /// RM09
    public var budget: Double { calculateWeeklyBudget(dailyGoal: dailyGoal) }
    /// RM10
    public var totalNet: Double { calculateWeeklyNetConsumption(dailyNets: days.map(\.net)) }
    /// RM11
    public var remaining: Double { calculateRemainingWeeklyBudget(budget: budget, consumed: totalNet) }

    public var loggedDays: [DayTotal] { days.filter(\.isLogged) }

    /// Logged days that are over. The day in progress is left out, since a half-eaten day would
    /// read as a big shortfall.
    public var completedDays: [DayTotal] {
        guard let inProgressDay else { return loggedDays }
        return loggedDays.filter { $0.date < inProgressDay }
    }

    /// Days the averages are built on: the completed ones, or the day in progress when it is
    /// the only data there is.
    private var averagedDays: [DayTotal] { completedDays.isEmpty ? loggedDays : completedDays }

    /// Average net calories per logged day; nil when nothing was logged.
    public var averageNet: Double? {
        averagedDays.isEmpty ? nil : averagedDays.map(\.net).reduce(0, +) / Double(averagedDays.count)
    }

    /// Average protein (g) per logged day; nil when nothing was logged.
    public var averageProtein: Double? {
        averagedDays.isEmpty ? nil : averagedDays.map(\.consumed.protein).reduce(0, +) / Double(averagedDays.count)
    }

    /// Signed sum of (net - goal) over the completed logged days: negative means under the goal.
    public var cumulativeGap: Double {
        completedDays.reduce(0) { $0 + $1.net - dailyGoal }
    }
}

/// Days left in the week counting `today` itself (Monday gives 7, Sunday gives 1).
public func weekRemainingDays(today: Date, calendar: Calendar = .current) -> Int {
    var calendar = calendar
    calendar.firstWeekday = 2
    let offset = (calendar.component(.weekday, from: today) - calendar.firstWeekday + 7) % 7
    return 7 - offset
}

/// F20: what is still available per remaining day; nil when no day is left.
public func calculateAverageAvailablePerDay(remainingBudget: Double, remainingDays: Int) -> Double? {
    remainingDays > 0 ? remainingBudget / Double(remainingDays) : nil
}
