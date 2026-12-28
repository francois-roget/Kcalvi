import Foundation

/// Consecutive days with something encoded (F23).
public struct Streak: Sendable, Equatable {
    public var current: Int
    public var best: Int

    public init(current: Int, best: Int) {
        self.current = current
        self.best = best
    }
}

/// F23 / RM13: a streak rewards regularity of encoding, never staying under a calorie goal.
/// `current` ends today, or yesterday while today is still empty, so it does not drop to zero
/// every morning before the first meal. `best` is the longest run in `loggedDays`.
public func calculateStreak(loggedDays: Set<Date>, today: Date, calendar: Calendar = .current) -> Streak {
    let days = Set(loggedDays.map { calendar.startOfDay(for: $0) })
    let todayStart = calendar.startOfDay(for: today)

    func previous(_ day: Date) -> Date? { calendar.date(byAdding: .day, value: -1, to: day) }

    var cursor: Date? = days.contains(todayStart) ? todayStart : previous(todayStart)
    var current = 0
    while let day = cursor, days.contains(day) {
        current += 1
        cursor = previous(day)
    }

    // A run starts at a day whose previous day is not logged.
    var best = 0
    for start in days where previous(start).map({ !days.contains($0) }) ?? true {
        var length = 0
        var day: Date? = start
        while let d = day, days.contains(d) {
            length += 1
            day = calendar.date(byAdding: .day, value: 1, to: d)
        }
        best = max(best, length)
    }
    return Streak(current: current, best: best)
}
