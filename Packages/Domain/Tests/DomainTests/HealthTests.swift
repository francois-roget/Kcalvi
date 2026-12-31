import Foundation
import Testing
@testable import Domain

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

private func date(_ iso: String) -> Date {
    try! Date(iso, strategy: .iso8601)
}

private func manual(_ iso: String, _ kg: Double) -> WeightEntry {
    WeightEntry(date: date(iso), weight: kg)
}

private func health(_ iso: String, _ kg: Double) -> WeightEntry {
    WeightEntry(date: date(iso), weight: kg, source: HealthSource.make(UUID()))
}

struct HealthSourceTests {
    @Test func `A source marker returns its sample id`() {
        let id = UUID()
        #expect(HealthSource.sampleID(from: HealthSource.make(id)) == id)
    }

    @Test(arguments: [nil, "", "health:", "health:not-a-uuid", "ciqual:12345", "HEALTH:5F2C3E7A-0000-0000-0000-000000000000"] as [String?])
    func `Anything else is not a Health marker`(source: String?) {
        #expect(HealthSource.sampleID(from: source) == nil)
    }
}

struct HealthConversionTests {
    private let id = UUID()

    @Test func `A valid weight becomes an entry that remembers its sample`() throws {
        let sample = HealthWeightSample(id: id, date: date("2026-12-30T07:30:00Z"), kilograms: 81.4)
        let entry = try #require(sample.makeWeightEntry())
        #expect(entry.weight == 81.4)
        #expect(entry.date == sample.date)
        #expect(HealthSource.sampleID(from: entry.source) == id)
    }

    @Test(arguments: [0.0, -5, 29.9, 300.1, 500, .nan, .infinity])
    func `An unusable weight is dropped`(kilograms: Double) {
        #expect(HealthWeightSample(id: id, date: .now, kilograms: kilograms).makeWeightEntry() == nil)
    }

    @Test func `A workout becomes an activity with the name the app supplies`() throws {
        let sample = HealthWorkoutSample(id: id, start: date("2026-12-30T18:00:00Z"), durationMinutes: 45, activeEnergyKcal: 320, activity: "running")
        let entry = try #require(sample.makeActivityEntry(name: "Course à pied"))
        #expect(entry.name == "Course à pied")
        #expect(entry.durationMinutes == 45)
        #expect(entry.caloriesBurned == 320)
        #expect(entry.date == sample.start)
        #expect(HealthSource.sampleID(from: entry.source) == id)
    }

    @Test(arguments: [nil, 0.0, -10, .nan, .infinity] as [Double?])
    func `A workout without usable energy counts as 0 kcal but is kept`(energy: Double?) throws {
        let sample = HealthWorkoutSample(id: id, start: .now, durationMinutes: 30, activeEnergyKcal: energy, activity: "yoga")
        let entry = try #require(sample.makeActivityEntry(name: "Yoga"))
        #expect(entry.caloriesBurned == 0)
    }

    @Test(arguments: [0.0, -1, .nan, .infinity])
    func `A workout without a usable duration is dropped`(minutes: Double) {
        let sample = HealthWorkoutSample(id: id, start: .now, durationMinutes: minutes, activeEnergyKcal: 100, activity: "yoga")
        #expect(sample.makeActivityEntry(name: "Yoga") == nil)
    }
}

struct VisibleWeightTests {
    @Test func `A Health weighing hides the hand-made ones of the same day`() {
        let shown = visibleWeights(
            manual: [manual("2026-12-30T08:00:00Z", 82.0), manual("2026-12-30T20:00:00Z", 82.3)],
            health: [health("2026-12-30T07:00:00Z", 81.4)], calendar: utc
        )
        #expect(shown.map(\.weight) == [81.4])
    }

    @Test func `Hand-made weighings stay on days without a Health one`() {
        let shown = visibleWeights(manual: [manual("2026-12-29T08:00:00Z", 82.0)], health: [health("2026-12-30T07:00:00Z", 81.4)], calendar: utc)
        #expect(shown.map(\.weight) == [81.4, 82.0])
    }

    @Test func `Two hand-made weighings the same day both stay`() {
        let shown = visibleWeights(manual: [manual("2026-12-30T06:00:00Z", 82.5), manual("2026-12-30T20:00:00Z", 82.1)], health: [], calendar: utc)
        #expect(shown.map(\.weight) == [82.1, 82.5])
    }

    @Test func `Two Health weighings the same day both stay`() {
        let shown = visibleWeights(manual: [], health: [health("2026-12-30T21:00:00Z", 81.9), health("2026-12-30T06:00:00Z", 81.2)], calendar: utc)
        #expect(shown.map(\.weight) == [81.9, 81.2])
    }

    @Test func `The day boundary follows the calendar`() {
        var paris = utc
        paris.timeZone = TimeZone(identifier: "Europe/Paris")!
        // 23:30 UTC on 29 December is already 30 December in Paris.
        let entries = [manual("2026-12-29T23:30:00Z", 82.0)]
        let other = [health("2026-12-30T08:00:00Z", 81.4)]
        #expect(visibleWeights(manual: entries, health: other, calendar: paris).map(\.weight) == [81.4])
        #expect(visibleWeights(manual: entries, health: other, calendar: utc).map(\.weight) == [81.4, 82.0])
    }

    @Test func `The hand-made weighing comes back when the Health one is gone`() {
        let handMade = [manual("2026-12-30T08:00:00Z", 82.0)]
        #expect(visibleWeights(manual: handMade, health: [health("2026-12-30T07:00:00Z", 81.4)], calendar: utc).map(\.weight) == [81.4])
        #expect(visibleWeights(manual: handMade, health: [], calendar: utc).map(\.weight) == [82.0])
    }

    @Test func `The list is newest first`() {
        let shown = visibleWeights(
            manual: [manual("2026-12-28T08:00:00Z", 83.0), manual("2026-12-30T08:00:00Z", 82.0)],
            health: [health("2026-12-29T08:00:00Z", 82.5)], calendar: utc
        )
        #expect(shown.map(\.weight) == [82.0, 82.5, 83.0])
    }
}

/// A fake Health that returns what it is told once, then nothing new.
private actor FakeHealth: HealthRepository {
    private var pending: HealthChanges?
    private let failure: DomainError?

    init(pending: HealthChanges? = nil, failure: DomainError? = nil) {
        self.pending = pending
        self.failure = failure
    }

    func changes(since anchors: HealthAnchors) async throws(DomainError) -> HealthChanges {
        if let failure { throw failure }
        defer { pending = nil }
        return pending ?? HealthChanges(anchors: anchors)
    }
}

struct HealthRepositoryTests {
    @Test func `Changes come through the protocol, then nothing new with the returned anchors`() async throws {
        let sample = HealthWeightSample(id: UUID(), date: .now, kilograms: 81.4)
        let gone = UUID()
        let anchors = HealthAnchors(weight: Data([1]), workout: Data([2]))
        let repository: any HealthRepository = FakeHealth(pending: HealthChanges(weights: [sample], deleted: [gone], anchors: anchors))

        let first = try await repository.changes(since: HealthAnchors())
        #expect(first.weights == [sample])
        #expect(first.deleted == [gone])
        #expect(first.anchors == anchors)

        let second = try await repository.changes(since: first.anchors)
        #expect(second.weights.isEmpty && second.workouts.isEmpty && second.deleted.isEmpty)
        #expect(second.anchors == anchors)
    }

    @Test func `An unavailable Health fails with its own error code`() async {
        let repository: any HealthRepository = FakeHealth(failure: .healthUnavailable(reason: "not on this device"))
        do {
            _ = try await repository.changes(since: HealthAnchors())
            Issue.record("Expected a failure")
        } catch {
            #expect(error.code == "HEALTH_UNAVAILABLE")
        }
    }
}

struct HealthIsolationTests {
    @Test func `Domain never imports HealthKit`() throws {
        let sources = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appending(path: "Sources/Domain")
        let files = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var scanned = 0
        for case let file as URL in files where file.pathExtension == "swift" {
            scanned += 1
            let text = try String(contentsOf: file, encoding: .utf8)
            #expect(!text.contains("import HealthKit"), "\(file.lastPathComponent) imports HealthKit")
        }
        #expect(scanned > 0)
    }
}
