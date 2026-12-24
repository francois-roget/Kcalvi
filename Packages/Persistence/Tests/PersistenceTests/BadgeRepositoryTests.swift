import Domain
import Foundation
import Testing
@testable import Persistence

@MainActor
struct BadgeRepositoryTests {
    let store: TestStore
    let diary: LocalDiaryRepository
    let activities: LocalActivityRepository
    let badges: LocalBadgeRepository
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        return calendar
    }()

    init() throws {
        store = try TestStore()
        diary = LocalDiaryRepository(context: store.context, calendar: calendar)
        activities = LocalActivityRepository(context: store.context, calendar: calendar)
        badges = LocalBadgeRepository(context: store.context, calendar: calendar)
    }

    /// September 2026: Monday the 7th starts the week under test.
    private func day(_ d: Int, hour: Int = 12) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: d, hour: hour)))
    }

    private func eat(_ d: Int, _ kcal: Double, meal: MealType = .lunch) throws {
        _ = try diary.create(DiaryEntry(
            date: try day(d), mealType: meal, source: .food(id: UUID(), portionID: nil), quantity: 1, unit: "x",
            nutrition: NutritionValues(calories: kcal, protein: 0, carbs: 0, fat: 0), label: "x"
        ))
    }

    private func types(_ list: [Badge]) -> Set<BadgeType> { Set(list.map(\.type)) }

    @Test func `A day in the target earns its badge, once`() throws {
        try eat(8, 1500)
        let first = try badges.reconcile(weekContaining: try day(8), dailyGoal: 1600, today: try day(8))
        #expect(types(first) == [.dailyGoalMet])
        #expect(try badges.reconcile(weekContaining: try day(8), dailyGoal: 1600, today: try day(8)).isEmpty)
        #expect(try badges.all().count == 1)
    }

    @Test func `A badge is revoked when a later entry pushes the day over the goal`() throws {
        try eat(8, 1500)
        try badges.reconcile(weekContaining: try day(8), dailyGoal: 1600, today: try day(8))
        try eat(8, 400, meal: .dinner)
        try badges.reconcile(weekContaining: try day(8), dailyGoal: 1600, today: try day(8))
        #expect(try badges.all().isEmpty)
    }

    @Test func `Journal complete and active day come from meals and activities`() throws {
        for meal in MealType.allCases { try eat(9, 400, meal: meal) }  // 1 600 kcal over four meals
        _ = try activities.create(ActivityEntry(date: try day(9), name: "Marche", durationMinutes: 30, caloriesBurned: 100))
        // 1 600 eaten, 100 burned: 1 500 net is 93.75 % of 1 600.
        let added = try badges.reconcile(weekContaining: try day(9), dailyGoal: 1600, today: try day(9))
        #expect(types(added) == [.dailyGoalMet, .journalComplete, .activeDay])
    }

    @Test func `Weekly badges wait for the week to end`() throws {
        for d in 7...13 { try eat(d, 1500) }  // 10 500 of 11 200: 93.75 %
        let during = try badges.reconcile(weekContaining: try day(10), dailyGoal: 1600, today: try day(10))
        #expect(!types(during).contains(.weeklyBudgetRespected))

        let after = try badges.reconcile(weekContaining: try day(10), dailyGoal: 1600, today: try day(14))
        #expect(types(after).contains(.weeklyBudgetRespected))
        #expect(types(after).contains(.perfectWeek))
        let weekly = try #require(try badges.all().first { $0.type == .weeklyBudgetRespected })
        #expect(weekly.periodStart == calendar.startOfDay(for: try day(7)))
        #expect(weekly.periodEnd == calendar.startOfDay(for: try day(13)))
    }

    @Test func `Other weeks are left alone`() throws {
        try eat(8, 1500)
        try eat(15, 1500)
        try badges.reconcile(weekContaining: try day(8), dailyGoal: 1600, today: try day(20))
        try badges.reconcile(weekContaining: try day(15), dailyGoal: 1600, today: try day(20))
        #expect(try badges.all().count == 2)
        // Deleting next week's entry and reconciling that week must not touch this week's badge.
        let next = try #require(try diary.entries(on: try day(15)).first)
        try diary.delete(next.id)
        try badges.reconcile(weekContaining: try day(15), dailyGoal: 1600, today: try day(20))
        #expect(try badges.all().count == 1)
    }

    @Test func `Writes report the days they touched`() throws {
        var touched: [Set<Date>] = []
        diary.onDaysChanged = { touched.append($0) }
        let entry = try diary.create(DiaryEntry(
            date: try day(8), mealType: .lunch, source: .food(id: UUID(), portionID: nil), quantity: 1, unit: "x",
            nutrition: .zero, label: "x"
        ))
        var moved = entry
        moved.date = try day(9)
        _ = try diary.update(moved)
        try diary.delete(entry.id)

        let start = { (d: Int) in self.calendar.startOfDay(for: try! self.day(d)) } // swiftlint:disable:this force_try
        #expect(touched == [[start(8)], [start(8), start(9)], [start(9)]])

        var activityDays: [Set<Date>] = []
        activities.onDaysChanged = { activityDays.append($0) }
        let walk = try activities.create(ActivityEntry(date: try day(8), name: "Marche", durationMinutes: 10, caloriesBurned: 50))
        try activities.delete(walk.id)
        #expect(activityDays == [[start(8)], [start(8)]])
    }

    @Test func `Observing badges emits the list now and after a change`() async throws {
        var iterator = badges.observeAll().makeAsyncIterator()
        #expect(await iterator.next() == [])
        try eat(8, 1500)
        try badges.reconcile(weekContaining: try day(8), dailyGoal: 1600, today: try day(8))
        #expect(await iterator.next()?.isEmpty == false)
    }
}
