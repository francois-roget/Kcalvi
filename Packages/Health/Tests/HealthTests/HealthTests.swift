import Domain
import Foundation
import HealthKit
import Testing
@testable import Health

// MARK: - Helpers

private func kilograms(_ kg: Double, at date: Date = Date(timeIntervalSince1970: 1_800_000_000)) -> HKQuantitySample {
    HKQuantitySample(type: HKQuantityType(.bodyMass), quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kg), start: date, end: date)
}

private func anchor(_ value: Int) -> HKQueryAnchor { HKQueryAnchor(fromValue: value) }

private func page<S: Sendable>(_ added: [S] = [], deleted: [UUID] = [], anchor value: Int) -> SamplePage<S> {
    SamplePage(added: added, deleted: deleted, anchor: anchor(value))
}

/// A reader that returns scripted pages, one per call, and records how it was called.
private actor FakeReader: SampleReader {
    nonisolated let isAvailable: Bool
    private var weightPages: [SamplePage<HKQuantitySample>]
    private var workoutPages: [SamplePage<HKWorkout>]
    private let failure: (any Error)?
    private(set) var weightCalls: [(anchor: HKQueryAnchor?, since: Date?, limit: Int)] = []
    private(set) var workoutCalls: [(anchor: HKQueryAnchor?, since: Date?, limit: Int)] = []
    private(set) var accessRequests = 0

    init(
        isAvailable: Bool = true, weightPages: [SamplePage<HKQuantitySample>] = [], workoutPages: [SamplePage<HKWorkout>] = [],
        failure: (any Error)? = nil
    ) {
        self.isAvailable = isAvailable
        self.weightPages = weightPages
        self.workoutPages = workoutPages
        self.failure = failure
    }

    func requestAccess() async throws {
        if let failure { throw failure }
        accessRequests += 1
    }

    func bodyMass(anchor: HKQueryAnchor?, since: Date?, limit: Int) async throws -> SamplePage<HKQuantitySample> {
        if let failure { throw failure }
        weightCalls.append((anchor, since, limit))
        return weightPages.isEmpty ? SamplePage(added: [], deleted: [], anchor: anchor ?? HKQueryAnchor(fromValue: 0)) : weightPages.removeFirst()
    }

    func workouts(anchor: HKQueryAnchor?, since: Date?, limit: Int) async throws -> SamplePage<HKWorkout> {
        if let failure { throw failure }
        workoutCalls.append((anchor, since, limit))
        return workoutPages.isEmpty ? SamplePage(added: [], deleted: [], anchor: anchor ?? HKQueryAnchor(fromValue: 0)) : workoutPages.removeFirst()
    }
}

private struct SomeHealthKitError: Error {}

private let fixedNow = Date(timeIntervalSince1970: 1_800_000_000)

private func repository(_ reader: FakeReader) -> HealthKitRepository {
    HealthKitRepository(reader: reader, now: { fixedNow })
}

// MARK: - Mapping

struct MappingTests {
    @Test func `A body-mass sample becomes kilograms with its id and date`() {
        let sample = kilograms(81.4)
        let mapped = sample.weightSample
        #expect(mapped.id == sample.uuid)
        #expect(mapped.date == sample.startDate)
        #expect(abs(mapped.kilograms - 81.4) < 1e-9)
    }

    @Test func `A weight saved in pounds is read in kilograms`() {
        let sample = HKQuantitySample(
            type: HKQuantityType(.bodyMass), quantity: HKQuantity(unit: .pound(), doubleValue: 180), start: .now, end: .now
        )
        #expect(abs(sample.weightSample.kilograms - 81.6466) < 0.001)
    }

    @Test(arguments: [
        (HKWorkoutActivityType.running, "running"), (.walking, "walking"), (.cycling, "cycling"), (.swimming, "swimming"),
        (.traditionalStrengthTraining, "strength"), (.functionalStrengthTraining, "strength"), (.highIntensityIntervalTraining, "hiit"),
        (.soccer, "football"), (.cardioDance, "dance"), (.archery, "other"),
    ])
    func `A workout type maps to a stable code`(type: HKWorkoutActivityType, code: String) {
        #expect(HealthActivityCode.code(for: type) == code)
    }

    @Test func `Every code the mapping can return is in the public list`() {
        let types: [HKWorkoutActivityType] = [.running, .walking, .cycling, .swimming, .hiking, .yoga, .traditionalStrengthTraining, .highIntensityIntervalTraining, .socialDance, .rowing, .elliptical, .pilates, .tennis, .soccer, .basketball, .archery]
        for type in types { #expect(HealthActivityCode.all.contains(HealthActivityCode.code(for: type))) }
        #expect(Set(HealthActivityCode.all).count == HealthActivityCode.all.count)
    }

    @Test func `A workout keeps its id, start, duration in minutes and code, and has no energy without statistics`() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let workout = HKWorkout(activityType: .running, start: start, end: start.addingTimeInterval(45 * 60))
        let mapped = workout.workoutSample
        #expect(mapped.id == workout.uuid)
        #expect(mapped.start == start)
        #expect(abs(mapped.durationMinutes - 45) < 1e-9)
        #expect(mapped.activity == "running")
        #expect(mapped.activeEnergyKcal == nil)
    }
}

// MARK: - Anchors

struct AnchorTests {
    @Test func `An anchor survives archiving`() throws {
        let data = try #require(AnchorCoding.encode(anchor(42)))
        #expect(AnchorCoding.decode(data) == anchor(42))
    }

    @Test(arguments: [nil, Data(), Data([1, 2, 3]), Data("not an archive".utf8)] as [Data?])
    func `Missing or unreadable anchor data reads as no anchor`(data: Data?) {
        #expect(AnchorCoding.decode(data) == nil)
    }
}

// MARK: - Sync

struct SyncTests {
    @Test func `Every batch is read and merged, deletions included`() async throws {
        let gone = UUID()
        let first = [kilograms(81.0), kilograms(81.2)]
        let reader = FakeReader(weightPages: [
            page(first, anchor: 1),
            page([kilograms(81.4)], deleted: [gone], anchor: 2),
            page([HKQuantitySample](), anchor: 3),
        ])
        let changes = try await repository(reader).changes(since: HealthAnchors())
        #expect(changes.weights.count == 3)
        #expect(changes.deleted == [gone])
        #expect(AnchorCoding.decode(changes.anchors.weight) == anchor(3))
        #expect(await reader.weightCalls.count == 3)
    }

    @Test func `A batch with only deletions does not stop the read`() async throws {
        let gone = UUID()
        let reader = FakeReader(weightPages: [
            page([HKQuantitySample](), deleted: [gone], anchor: 1),
            page([kilograms(81.4)], anchor: 2),
            page([HKQuantitySample](), anchor: 3),
        ])
        let changes = try await repository(reader).changes(since: HealthAnchors())
        #expect(changes.deleted == [gone])
        #expect(changes.weights.count == 1)
    }

    @Test func `The first import is bounded, a later one is not`() async throws {
        let first = FakeReader()
        _ = try await repository(first).changes(since: HealthAnchors())
        let weightSince = try #require(await first.weightCalls.first?.since)
        let workoutSince = try #require(await first.workoutCalls.first?.since)
        let calendar = Calendar(identifier: .gregorian)
        #expect(weightSince == calendar.date(byAdding: .month, value: -12, to: fixedNow))
        #expect(workoutSince == calendar.date(byAdding: .day, value: -90, to: fixedNow))
        #expect(await first.weightCalls.first?.limit == 500)

        let later = FakeReader()
        let saved = HealthAnchors(weight: AnchorCoding.encode(anchor(5)), workout: AnchorCoding.encode(anchor(6)))
        _ = try await repository(later).changes(since: saved)
        #expect(await later.weightCalls.first?.since == nil)
        #expect(await later.workoutCalls.first?.since == nil)
    }

    @Test func `The anchors a sync returns feed the next one`() async throws {
        let reader = FakeReader(weightPages: [page([kilograms(81.4)], anchor: 7), page([HKQuantitySample](), anchor: 8)])
        let repository = repository(reader)
        let first = try await repository.changes(since: HealthAnchors())
        _ = try await repository.changes(since: first.anchors)
        let calls = await reader.weightCalls
        #expect(calls.first?.anchor == nil)
        #expect(calls.last?.anchor == anchor(8))
    }

    @Test func `An unreadable saved anchor starts the bounded first import again`() async throws {
        let reader = FakeReader()
        _ = try await repository(reader).changes(since: HealthAnchors(weight: Data([9, 9]), workout: nil))
        #expect(await reader.weightCalls.first?.anchor == nil)
        #expect(await reader.weightCalls.first?.since != nil)
    }

    @Test func `Weights and workouts are separate reads`() async throws {
        let reader = FakeReader(weightPages: [page([kilograms(81.4)], anchor: 1), page([HKQuantitySample](), anchor: 2)])
        let changes = try await repository(reader).changes(since: HealthAnchors())
        #expect(changes.weights.count == 1)
        #expect(changes.workouts.isEmpty)
        #expect(await reader.workoutCalls.count == 1)
    }
}

// MARK: - Failures and permission

struct FailureTests {
    @Test func `Health not available gives its own error code`() async {
        let repository = repository(FakeReader(isAvailable: false))
        do {
            _ = try await repository.changes(since: HealthAnchors())
            Issue.record("Expected a failure")
        } catch {
            #expect(error.code == "HEALTH_UNAVAILABLE")
        }
    }

    @Test func `A HealthKit error becomes the Domain error`() async {
        let repository = repository(FakeReader(failure: SomeHealthKitError()))
        do {
            _ = try await repository.changes(since: HealthAnchors())
            Issue.record("Expected a failure")
        } catch {
            #expect(error.code == "HEALTH_UNAVAILABLE")
        }
    }

    @Test func `Asking for access reaches the reader once`() async throws {
        let reader = FakeReader()
        try await repository(reader).requestAccess()
        #expect(await reader.accessRequests == 1)
    }

    @Test func `Asking for access when Health is not available fails`() async {
        do {
            try await repository(FakeReader(isAvailable: false)).requestAccess()
            Issue.record("Expected a failure")
        } catch {
            #expect(error.code == "HEALTH_UNAVAILABLE")
        }
    }

    @Test func `The package has no network code and depends only on Domain`() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let files = try #require(FileManager.default.enumerator(at: root.appending(path: "Sources/Health"), includingPropertiesForKeys: nil))
        var scanned = 0
        for case let file as URL in files where file.pathExtension == "swift" {
            scanned += 1
            let text = try String(contentsOf: file, encoding: .utf8)
            for word in ["URLSession", "URLRequest", "import Network", "CFNetwork", "NWConnection", "import Persistence", "import SwiftData", "print(", "NSLog", "os_log", "Logger(", "UserDefaults"] {
                #expect(!text.contains(word), "\(file.lastPathComponent) uses \(word)")
            }
        }
        #expect(scanned > 0)
        let manifest = try String(contentsOf: root.appending(path: "Package.swift"), encoding: .utf8)
        #expect(manifest.components(separatedBy: ".package(").count - 1 == 1, "Only Domain is allowed")
    }
}
