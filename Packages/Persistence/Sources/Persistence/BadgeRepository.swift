import Domain
import Foundation
import SwiftData

@MainActor
public protocol BadgeRepository {
    /// Every badge, most recently earned first.
    func all() throws(DomainError) -> [Badge]
    /// Emits `all()` now and after every later save.
    func observeAll() -> AsyncStream<[Badge]>
    /// Recomputes the badges of the Monday-to-Sunday week containing `day` from the stored diary and
    /// activities, against `dailyGoal`: adds those now earned and removes those no longer earned,
    /// so the stored badges always match the data (a later entry can lose a day's badge).
    /// Weekly badges only exist once the week is over (relative to `today`).
    /// Returns the badges that were newly added.
    @discardableResult
    func reconcile(weekContaining day: Date, dailyGoal: Double, today: Date) throws(DomainError) -> [Badge]
}

@MainActor
public final class LocalBadgeRepository: BadgeRepository {
    private let context: ModelContext
    private let calendar: Calendar

    public init(context: ModelContext, calendar: Calendar = .current) {
        self.context = context
        self.calendar = calendar
    }

    public func all() throws(DomainError) -> [Badge] {
        let descriptor = FetchDescriptor<BadgeModel>(sortBy: [SortDescriptor(\.earnedDate, order: .reverse)])
        return try context.fetchOrThrow(descriptor).compactMap { $0.toDomain() }
    }

    public func observeAll() -> AsyncStream<[Badge]> {
        observeChanges(owner: self) { try $0.all() }
    }

    public func reconcile(weekContaining day: Date, dailyGoal: Double, today: Date = .now) throws(DomainError) -> [Badge] {
        let (weekStart, weekEnd) = weekBoundaries(containing: day, calendar: calendar)
        let rangeEnd = weekEnd.addingTimeInterval(0.001)

        let diary = try context.fetchOrThrow(FetchDescriptor<DiaryEntryModel>(
            predicate: #Predicate { $0.date >= weekStart && $0.date < rangeEnd }
        )).map { $0.toDomain() }
        let activities = try context.fetchOrThrow(FetchDescriptor<ActivityEntryModel>(
            predicate: #Predicate { $0.date >= weekStart && $0.date < rangeEnd }
        )).map { $0.toDomain() }

        let totals = buildDayTotals(start: weekStart, days: 7, diary: diary, activities: activities, calendar: calendar)
        var mealsByDay: [Date: Set<MealType>] = [:]
        for entry in diary { mealsByDay[calendar.startOfDay(for: entry.date), default: []].insert(entry.mealType) }

        let stats = WeeklyStats(days: totals, dailyGoal: dailyGoal)
        let isComplete = weekEnd < calendar.startOfDay(for: today)
        let wanted = Set(evaluateBadges(week: stats, mealsByDay: mealsByDay, weekIsComplete: isComplete))

        let stored = try context.fetchOrThrow(FetchDescriptor<BadgeModel>(
            predicate: #Predicate { $0.periodStart >= weekStart && $0.periodStart < rangeEnd }
        ))
        var kept = Set<EarnedBadge>()
        for row in stored {
            guard let type = BadgeType(rawValue: row.typeRaw) else { continue }
            let key = EarnedBadge(type: type, periodStart: row.periodStart, periodEnd: row.periodEnd)
            if wanted.contains(key), kept.insert(key).inserted { continue }
            context.delete(row)  // no longer earned, or a duplicate
        }

        var added: [Badge] = []
        for key in wanted.subtracting(kept).sorted(by: { ($0.periodStart, $0.type.rawValue) < ($1.periodStart, $1.type.rawValue) }) {
            let badge = Badge(type: key.type, earnedDate: today, periodStart: key.periodStart, periodEnd: key.periodEnd)
            context.insert(BadgeModel(badge))
            added.append(badge)
        }
        try context.saveOrRollback()
        return added
    }
}
