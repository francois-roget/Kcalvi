import Domain
import Foundation
import Testing
@testable import Persistence

@MainActor
struct DiaryRepositoryTests {
    let store: TestStore
    let foods: LocalFoodRepository
    let diary: LocalDiaryRepository
    let calendar = Calendar(identifier: .gregorian)

    init() throws {
        store = try TestStore()
        foods = LocalFoodRepository(context: store.context)
        diary = LocalDiaryRepository(context: store.context, calendar: calendar)
    }

    private func date(day: Int, hour: Int = 12) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: day, hour: hour)))
    }

    @Test func `Normalizes the entry date to the start of its day`() throws {
        let created = try diary.create(makeDiaryEntry(date: try date(day: 3, hour: 18)))
        #expect(created.date == calendar.startOfDay(for: try date(day: 3)))
    }

    @Test func `Lists only the entries of the requested local day`() throws {
        _ = try diary.create(makeDiaryEntry(date: try date(day: 3, hour: 8), label: "matin"))
        _ = try diary.create(makeDiaryEntry(date: try date(day: 3, hour: 23), label: "soir"))
        _ = try diary.create(makeDiaryEntry(date: try date(day: 4, hour: 0), label: "demain"))

        #expect(try diary.entries(on: try date(day: 3)).map(\.label) == ["matin", "soir"])
        #expect(try diary.entries(on: try date(day: 4)).map(\.label) == ["demain"])
        #expect(try diary.entries(on: try date(day: 5)).isEmpty)
    }

    @Test func `Rejects a negative quantity (RM14)`() throws {
        var entry = makeDiaryEntry()
        entry.quantity = -1
        #expect(throws: DomainError.negativeValue(field: "quantity")) { try diary.create(entry) }
        #expect(try store.count(DiaryEntryModel.self) == 0)
    }

    @Test func `A recipe source round-trips without a food or portion`() throws {
        let recipeID = UUID()
        var entry = makeDiaryEntry()
        entry.source = .recipe(id: recipeID)
        let created = try diary.create(entry)
        #expect(try diary.findByID(created.id).source == .recipe(id: recipeID))
    }

    @Test func `Update moves an entry to another day and changes its meal`() throws {
        let created = try diary.create(makeDiaryEntry(date: try date(day: 3)))
        var edited = created
        edited.date = try date(day: 5, hour: 9)
        edited.mealType = .dinner
        edited.quantity = 300
        _ = try diary.update(edited)

        #expect(try diary.entries(on: try date(day: 3)).isEmpty)
        let moved = try diary.entries(on: try date(day: 5))
        #expect(moved.map(\.mealType) == [.dinner])
        #expect(moved.first?.quantity == 300)
    }

    @Test func `Deletes an entry and reports a missing one`() throws {
        let created = try diary.create(makeDiaryEntry())
        try diary.delete(created.id)
        #expect(try store.count(DiaryEntryModel.self) == 0)
        #expect(throws: DomainError.notFound(entity: "DiaryEntry")) { try diary.delete(created.id) }
    }

    // MARK: RM16, immutable history

    @Test func `RM16 editing a food never changes past diary entries`() throws {
        let food = try foods.create(makeFood(name: "Riz", calories: 130))
        let entry = try diary.create(makeDiaryEntry(foodID: food.id, calories: 195, label: "Riz"))

        var edited = food
        edited.name = "Riz modifié"
        edited.nutrition.calories = 999
        _ = try foods.update(edited)

        let stored = try diary.findByID(entry.id)
        #expect(stored.nutrition.calories == 195)
        #expect(stored.label == "Riz")
    }

    @Test func `RM16 deleting a food leaves its diary entries intact`() throws {
        let food = try foods.create(makeFood())
        let entry = try diary.create(makeDiaryEntry(foodID: food.id, calories: 195))

        try foods.delete(food.id)

        #expect(try store.count(FoodModel.self) == 0)
        let stored = try diary.findByID(entry.id)
        #expect(stored.nutrition.calories == 195)
        #expect(stored.source == .food(id: food.id, portionID: nil))
    }

    @Test func `Observing a day emits the entries now and after a new one`() async throws {
        let day = try date(day: 3)
        var iterator = diary.observeEntries(on: day).makeAsyncIterator()
        #expect(await iterator.next()?.isEmpty == true)

        _ = try diary.create(makeDiaryEntry(date: day, label: "riz"))
        #expect(await iterator.next()?.map(\.label) == ["riz"])
    }

    @Test func recentSourcesAreMostRecentFirstAndDeduplicated() throws {
        let rice = UUID(), egg = UUID(), tea = UUID()
        _ = try diary.create(makeDiaryEntry(foodID: rice, date: try date(day: 1)))
        _ = try diary.create(makeDiaryEntry(foodID: egg, date: try date(day: 2)))
        _ = try diary.create(makeDiaryEntry(foodID: rice, date: try date(day: 3)))
        _ = try diary.create(makeDiaryEntry(foodID: tea, date: try date(day: 3)))

        let ids = try diary.recentSources(limit: 10).map { source -> UUID in
            switch source {
            case .food(let id, _), .recipe(let id): id
            }
        }
        // Same day: the line written last comes first. Rice appears once, at its latest use.
        #expect(ids == [tea, rice, egg])
        #expect(try diary.recentSources(limit: 2).count == 2)
        #expect(try diary.recentSources(limit: 0).isEmpty)
    }

    @Test func daysWithEntriesListsOnlyFilledDaysInRange() throws {
        _ = try diary.create(makeDiaryEntry(date: try date(day: 3, hour: 8)))
        _ = try diary.create(makeDiaryEntry(date: try date(day: 3, hour: 20)))
        _ = try diary.create(makeDiaryEntry(date: try date(day: 5)))
        _ = try diary.create(makeDiaryEntry(date: try date(day: 9)))

        let days = try diary.daysWithEntries(from: try date(day: 1, hour: 0), to: try date(day: 8, hour: 0))
        #expect(days == [calendar.startOfDay(for: try date(day: 3)), calendar.startOfDay(for: try date(day: 5))])
    }

    @Test func entriesInRangeCoverWholeDaysAndExcludeTheEnd() throws {
        _ = try diary.create(makeDiaryEntry(date: try date(day: 2, hour: 23), label: "avant"))
        _ = try diary.create(makeDiaryEntry(date: try date(day: 3, hour: 0), label: "début"))
        _ = try diary.create(makeDiaryEntry(date: try date(day: 9, hour: 23), label: "fin"))
        _ = try diary.create(makeDiaryEntry(date: try date(day: 10, hour: 0), label: "après"))

        let week = try diary.entries(from: try date(day: 3, hour: 15), to: try date(day: 10, hour: 9))
        #expect(week.map(\.label) == ["début", "fin"])
    }
}
