import Domain
import Foundation
import SwiftData
import Testing
@testable import Persistence

@MainActor
struct HealthImportRepositoryTests {
    let store: TestStore
    let importer: LocalHealthImportRepository
    let weights: LocalWeightRepository
    let activities: LocalActivityRepository
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    init() throws {
        store = try TestStore()
        let calendar = self.calendar
        importer = LocalHealthImportRepository(context: store.context, calendar: calendar, now: { Date(timeIntervalSince1970: 1_800_000_000) })
        weights = LocalWeightRepository(context: store.context, calendar: calendar)
        activities = LocalActivityRepository(context: store.context, calendar: calendar)
    }

    private func day(_ d: Int, hour: Int = 8) throws -> Date {
        try #require(calendar.date(from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 12, day: d, hour: hour)))
    }

    private func weightSample(_ kg: Double, day d: Int, id: UUID = UUID()) throws -> HealthWeightSample {
        HealthWeightSample(id: id, date: try day(d), kilograms: kg)
    }

    private func workout(id: UUID = UUID(), day d: Int, minutes: Double = 40, kcal: Double? = 300) throws -> HealthWorkoutSample {
        HealthWorkoutSample(id: id, start: try day(d, hour: 18), durationMinutes: minutes, activeEnergyKcal: kcal, activity: "running")
    }

    private func apply(_ changes: HealthChanges) throws -> HealthImportResult {
        try importer.apply(changes, activityName: { _ in "Course" })
    }

    // MARK: Source kept by the repositories

    @Test func `A weight keeps its source through create and update`() throws {
        let source = HealthSource.make(UUID())
        let created = try weights.create(WeightEntry(date: try day(30), weight: 81.4, source: source))
        #expect(created.source == source)
        var edited = created
        edited.weight = 81.0
        edited.source = nil // an update never changes where an entry came from
        #expect(try weights.update(edited).source == source)
    }

    @Test func `An activity keeps its source through create and update`() throws {
        let source = HealthSource.make(UUID())
        let created = try activities.create(ActivityEntry(date: try day(30), name: "Course", durationMinutes: 30, caloriesBurned: 250, source: source))
        #expect(created.source == source)
        var edited = created
        edited.caloriesBurned = 260
        edited.source = nil
        #expect(try activities.update(edited).source == source)
    }

    // MARK: Import

    @Test func `Importing adds weights and workouts that remember their sample`() throws {
        let weightID = UUID()
        let workoutID = UUID()
        let result = try apply(HealthChanges(weights: [try weightSample(81.4, day: 30, id: weightID)], workouts: [try workout(id: workoutID, day: 30)]))
        #expect(result.addedWeights == 1 && result.addedWorkouts == 1)
        let weight = try #require(try weights.all().first)
        #expect(weight.weight == 81.4)
        #expect(HealthSource.sampleID(from: weight.source) == weightID)
        let activity = try #require(try activities.entries(on: try day(30)).first)
        #expect(activity.name == "Course")
        #expect(activity.caloriesBurned == 300)
        #expect(activity.date == calendar.startOfDay(for: try day(30)))
        #expect(HealthSource.sampleID(from: activity.source) == workoutID)
        #expect(result.activityDays == [calendar.startOfDay(for: try day(30))])
    }

    @Test func `Importing the same changes twice gives the same rows`() throws {
        let changes = HealthChanges(weights: [try weightSample(81.4, day: 30)], workouts: [try workout(day: 30)])
        _ = try apply(changes)
        let second = try apply(changes)
        #expect(second.isEmpty)
        #expect(try store.count(WeightEntryModel.self) == 1)
        #expect(try store.count(ActivityEntryModel.self) == 1)
    }

    @Test func `Unusable samples are skipped, a workout without energy is kept at 0 kcal`() throws {
        let result = try apply(HealthChanges(
            weights: [try weightSample(0, day: 30), try weightSample(500, day: 30)],
            workouts: [try workout(day: 30, minutes: 0), try workout(day: 30, kcal: nil)]
        ))
        #expect(result.addedWeights == 0)
        #expect(result.addedWorkouts == 1)
        #expect(try activities.entries(on: try day(30)).first?.caloriesBurned == 0)
    }

    // MARK: Deletions

    @Test func `A deletion removes only the entry of that sample`() throws {
        let goneWeight = UUID()
        let goneWorkout = UUID()
        let keptWeight = UUID()
        _ = try weights.create(WeightEntry(date: try day(29), weight: 82.0)) // hand-made
        _ = try apply(HealthChanges(
            weights: [try weightSample(81.4, day: 30, id: goneWeight), try weightSample(81.0, day: 31, id: keptWeight)],
            workouts: [try workout(id: goneWorkout, day: 30)]
        ))
        let result = try apply(HealthChanges(deleted: [goneWeight, goneWorkout, UUID()]))
        #expect(result.removedWeights == 1 && result.removedWorkouts == 1)
        #expect(result.activityDays == [calendar.startOfDay(for: try day(30))])
        #expect(try weights.all().map(\.weight) == [81.0, 82.0])
        #expect(try store.count(ActivityEntryModel.self) == 0)
    }

    @Test func `A deletion never touches a hand-made entry`() throws {
        // A hand-made entry has no marker, so no deleted id can match it.
        let handMade = try weights.create(WeightEntry(date: try day(30), weight: 82.0))
        _ = try apply(HealthChanges(deleted: [handMade.id, UUID()]))
        #expect(try weights.all().map(\.weight) == [82.0])
    }

    // MARK: Anchors

    @Test func `Anchors are empty before the first import and saved with it`() throws {
        #expect(try importer.anchors() == HealthAnchors())
        let anchors = HealthAnchors(weight: Data([1, 2]), workout: Data([3]))
        _ = try apply(HealthChanges(weights: [try weightSample(81.4, day: 30)], anchors: anchors))
        #expect(try importer.anchors() == anchors)
    }

    @Test func `A missing new anchor keeps the old one`() throws {
        _ = try apply(HealthChanges(anchors: HealthAnchors(weight: Data([1]), workout: Data([2]))))
        _ = try apply(HealthChanges(anchors: HealthAnchors(weight: Data([9]), workout: nil)))
        #expect(try importer.anchors() == HealthAnchors(weight: Data([9]), workout: Data([2])))
    }

    @Test func `Only one sync state row ever exists`() throws {
        _ = try apply(HealthChanges(anchors: HealthAnchors(weight: Data([1]))))
        _ = try apply(HealthChanges(anchors: HealthAnchors(weight: Data([2]))))
        #expect(try store.count(HealthSyncStateModel.self) == 1)
    }

    // MARK: The weight list (option A)

    @Test func `A Health weighing hides the hand-made ones of its day, nothing is deleted`() throws {
        let handMade = try weights.create(WeightEntry(date: try day(30, hour: 7), weight: 82.0))
        _ = try weights.create(WeightEntry(date: try day(29), weight: 82.6))
        let health = UUID()
        _ = try apply(HealthChanges(weights: [try weightSample(81.4, day: 30, id: health)]))
        #expect(try weights.all().map(\.weight) == [81.4, 82.6])
        #expect(try weights.findByID(handMade.id).weight == 82.0)

        _ = try apply(HealthChanges(deleted: [health]))
        #expect(try weights.all().map(\.weight) == [82.0, 82.6])
    }

    @Test func `Two hand-made weighings the same day both show without Health`() throws {
        _ = try weights.create(WeightEntry(date: try day(30, hour: 7), weight: 82.0))
        _ = try weights.create(WeightEntry(date: try day(30, hour: 21), weight: 82.4))
        #expect(try weights.all().map(\.weight) == [82.4, 82.0])
    }

    // MARK: Erase

    @Test func `Erasing all data also erases imports and the sync state`() throws {
        _ = try apply(HealthChanges(weights: [try weightSample(81.4, day: 30)], workouts: [try workout(day: 30)], anchors: HealthAnchors(weight: Data([1]))))
        try LocalDataRepository(context: store.context).eraseAll()
        #expect(try store.count(WeightEntryModel.self) == 0)
        #expect(try store.count(ActivityEntryModel.self) == 0)
        #expect(try store.count(HealthSyncStateModel.self) == 0)
        #expect(try importer.anchors() == HealthAnchors())
    }
}


// MARK: - Erasing the store file

@MainActor
struct EraseFileTests {
    private func bytes(of url: URL) -> Data {
        ["", "-wal"].reduce(into: Data()) { $0.append((try? Data(contentsOf: URL(filePath: url.path + $1))) ?? Data()) }
    }

    @Test func `Erasing all data leaves no imported text in the store file, and the store stays usable`() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "erase-\(UUID().uuidString).store")
        defer { for suffix in ["", "-shm", "-wal"] { try? FileManager.default.trashItem(at: URL(filePath: url.path + suffix), resultingItemURL: nil) } }
        let container = try PersistenceStack.makeContainer(configuration: ModelConfiguration(url: url))
        let context = container.mainContext
        let marker = "UNIQUEMARKERZXQ"
        let importer = LocalHealthImportRepository(context: context)
        let sample = HealthWorkoutSample(id: UUID(), start: .now, durationMinutes: 30, activeEnergyKcal: 200, activity: "running")
        _ = try importer.apply(HealthChanges(workouts: [sample], anchors: HealthAnchors(workout: Data([1]))), activityName: { _ in marker })
        try context.save()
        #expect(bytes(of: url).range(of: Data(marker.utf8)) != nil, "The marker must be in the file before the erase")

        try LocalDataRepository(context: context).eraseAll()
        #expect(bytes(of: url).range(of: Data(marker.utf8)) == nil, "Deleted rows must not stay in the file")

        _ = try importer.apply(HealthChanges(workouts: [sample], anchors: HealthAnchors(workout: Data([2]))), activityName: { _ in "Again" })
        #expect(try context.fetchCount(FetchDescriptor<ActivityEntryModel>()) == 1)
    }
}

// MARK: - Migration from stores written before Apple Health

@MainActor
struct HealthMigrationTests {
    private func makeStoreURL() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "migration-\(UUID().uuidString).store")
    }

    private func trash(_ url: URL) {
        for suffix in ["", "-shm", "-wal"] { try? FileManager.default.trashItem(at: URL(filePath: url.path + suffix), resultingItemURL: nil) }
    }

    private func check(_ container: ModelContainer, weightID: UUID, activityID: UUID) throws {
        let context = container.mainContext
        let weights = LocalWeightRepository(context: context)
        let activities = LocalActivityRepository(context: context)
        let weight = try weights.findByID(weightID)
        #expect(weight.weight == 82.4)
        #expect(weight.notes == "avant")
        #expect(weight.source == nil)
        let activity = try activities.findByID(activityID)
        #expect(activity.name == "Marche")
        #expect(activity.caloriesBurned == 141)
        #expect(activity.source == nil)
        // The new parts work on the migrated store.
        let importer = LocalHealthImportRepository(context: context)
        let sample = HealthWeightSample(id: UUID(), date: .now, kilograms: 81.0)
        _ = try importer.apply(HealthChanges(weights: [sample], anchors: HealthAnchors(weight: Data([1]))), activityName: { _ in "x" })
        #expect(try importer.anchors().weight == Data([1]))
        #expect(try context.fetchCount(FetchDescriptor<WeightEntryModel>()) == 2)
    }

    @Test func `A store written with schema 2 opens with schema 3 and keeps its weights and activities`() throws {
        let url = makeStoreURL()
        defer { trash(url) }
        let weightID = UUID()
        let activityID = UUID()
        do {
            let old = try ModelContainer(for: Schema(versionedSchema: SchemaV2.self), configurations: ModelConfiguration(url: url))
            old.mainContext.insert(LegacyModels.WeightEntryModel(id: weightID, date: .now, weight: 82.4, notes: "avant"))
            old.mainContext.insert(LegacyModels.ActivityEntryModel(id: activityID, date: .now, name: "Marche", durationMinutes: 30, caloriesBurned: 141))
            try old.mainContext.save()
        }
        let container = try PersistenceStack.makeContainer(configuration: ModelConfiguration(url: url))
        try check(container, weightID: weightID, activityID: activityID)
    }

    @Test func `A store written with schema 1 opens with schema 3 and keeps its weights and activities`() throws {
        let url = makeStoreURL()
        defer { trash(url) }
        let weightID = UUID()
        let activityID = UUID()
        do {
            let old = try ModelContainer(for: Schema(versionedSchema: SchemaV1.self), configurations: ModelConfiguration(url: url))
            old.mainContext.insert(LegacyModels.WeightEntryModel(id: weightID, date: .now, weight: 82.4, notes: "avant"))
            old.mainContext.insert(LegacyModels.ActivityEntryModel(id: activityID, date: .now, name: "Marche", durationMinutes: 30, caloriesBurned: 141))
            try old.mainContext.save()
        }
        let container = try PersistenceStack.makeContainer(configuration: ModelConfiguration(url: url))
        try check(container, weightID: weightID, activityID: activityID)
    }
}
