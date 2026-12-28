import Domain
import Foundation
import Testing
@testable import Persistence

@MainActor
struct ActivityRepositoryTests {
    let store: TestStore
    let activities: LocalActivityRepository
    let calendar = Calendar(identifier: .gregorian)

    init() throws {
        store = try TestStore()
        activities = LocalActivityRepository(context: store.context, calendar: calendar)
    }

    private func date(day: Int, hour: Int = 12) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: day, hour: hour)))
    }

    @Test("Normalizes the date to the start of its day and lists by day")
    func listsByDay() throws {
        let created = try activities.create(makeActivity(date: try date(day: 3, hour: 18)))
        #expect(created.date == calendar.startOfDay(for: try date(day: 3)))
        _ = try activities.create(makeActivity(date: try date(day: 4)))

        #expect(try activities.entries(on: try date(day: 3, hour: 7)).map(\.id) == [created.id])
        #expect(try activities.entries(on: try date(day: 5)).isEmpty)
    }

    @Test("RM05 burned calories sum the day's activities")
    func burnedSum() throws {
        _ = try activities.create(makeActivity(date: try date(day: 3), calories: 140))
        _ = try activities.create(makeActivity(date: try date(day: 3), calories: 210))
        #expect(calculateBurnedCalories(try activities.entries(on: try date(day: 3))) == 350)
    }

    @Test("RM14 refuses negative duration or calories")
    func refusesNegative() throws {
        #expect(throws: DomainError.negativeValue(field: "caloriesBurned")) {
            try activities.create(makeActivity(calories: -1))
        }
        #expect(throws: DomainError.negativeValue(field: "duration")) {
            try activities.create(makeActivity(minutes: -5))
        }
        #expect(try store.count(ActivityEntryModel.self) == 0)
    }

    @Test("Updates and deletes an entry, and reports a missing one")
    func updateDelete() throws {
        var entry = try activities.create(makeActivity(date: try date(day: 3)))
        entry.caloriesBurned = 99
        #expect(try activities.update(entry).caloriesBurned == 99)
        try activities.delete(entry.id)
        #expect(throws: DomainError.notFound(entity: "ActivityEntry")) { try activities.delete(entry.id) }
    }

    @Test("Lists activities of a range of days, end excluded")
    func rangeListing() throws {
        _ = try activities.create(makeActivity(date: try date(day: 2), name: "avant"))
        _ = try activities.create(makeActivity(date: try date(day: 3), name: "dedans"))
        _ = try activities.create(makeActivity(date: try date(day: 10), name: "après"))
        #expect(try activities.entries(from: try date(day: 3), to: try date(day: 10)).map(\.name) == ["dedans"])
    }

    @Test("Observing a day emits now and after a new entry")
    func observes() async throws {
        var iterator = activities.observeEntries(on: try date(day: 3)).makeAsyncIterator()
        #expect(await iterator.next() == [])
        _ = try activities.create(makeActivity(date: try date(day: 3)))
        #expect(await iterator.next()?.count == 1)
    }
}

@MainActor
struct WeightRepositoryTests {
    let store: TestStore
    let weights: LocalWeightRepository
    let calendar = Calendar(identifier: .gregorian)

    init() throws {
        store = try TestStore()
        weights = LocalWeightRepository(context: store.context)
    }

    private func date(day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: day, hour: 8)))
    }

    @Test("Lists every weighing, newest first")
    func newestFirst() throws {
        _ = try weights.create(WeightEntry(date: try date(day: 1), weight: 82))
        _ = try weights.create(WeightEntry(date: try date(day: 8), weight: 81.2))
        _ = try weights.create(WeightEntry(date: try date(day: 4), weight: 81.6))
        #expect(try weights.all().map(\.weight) == [81.2, 81.6, 82])
    }

    @Test("Refuses a weight outside 30...300 kg")
    func refusesOutOfRange() throws {
        #expect(throws: DomainError.outOfRange(field: "Weight", min: 30, max: 300)) {
            try weights.create(WeightEntry(date: .now, weight: 12))
        }
        #expect(throws: DomainError.outOfRange(field: "Weight", min: 30, max: 300)) {
            try weights.create(WeightEntry(date: .now, weight: 400))
        }
    }

    @Test("Updates and deletes a weighing")
    func updateDelete() throws {
        var entry = try weights.create(WeightEntry(date: try date(day: 1), weight: 82))
        entry.weight = 81.5
        #expect(try weights.update(entry).weight == 81.5)
        #expect(try weights.findByID(entry.id).weight == 81.5)
        try weights.delete(entry.id)
        #expect(try weights.all().isEmpty)
        #expect(throws: DomainError.notFound(entity: "WeightEntry")) { try weights.delete(entry.id) }
    }

    @Test("Observing emits the list now and after a new weighing")
    func observes() async throws {
        var iterator = weights.observeAll().makeAsyncIterator()
        #expect(await iterator.next() == [])
        _ = try weights.create(WeightEntry(date: .now, weight: 80))
        #expect(await iterator.next()?.count == 1)
    }
}
