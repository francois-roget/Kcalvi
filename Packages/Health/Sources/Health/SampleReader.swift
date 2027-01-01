import Foundation
import HealthKit

/// One batch of an anchored query: what was added, what was deleted, and where the query stopped.
struct SamplePage<Sample: Sendable>: Sendable {
    var added: [Sample]
    var deleted: [UUID]
    var anchor: HKQueryAnchor
}

/// The few HealthKit calls the sync needs, behind a seam so the logic can be tested with a fake
/// (the real store needs a device and the user's permission).
protocol SampleReader: Sendable {
    var isAvailable: Bool { get }
    func requestAccess() async throws
    /// Body-mass samples after `anchor` (all of them when nil), limited to `since` when given.
    func bodyMass(anchor: HKQueryAnchor?, since: Date?, limit: Int) async throws -> SamplePage<HKQuantitySample>
    func workouts(anchor: HKQueryAnchor?, since: Date?, limit: Int) async throws -> SamplePage<HKWorkout>
}

/// The real reader, over `HKHealthStore`.
struct StoreReader: SampleReader {
    let store: HKHealthStore

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestAccess() async throws {
        // Read only: nothing is shared. Active energy is needed to read a workout's energy.
        let types: Set<HKObjectType> = [
            HKQuantityType(.bodyMass), HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned),
        ]
        try await store.requestAuthorization(toShare: [], read: types)
    }

    func bodyMass(anchor: HKQueryAnchor?, since: Date?, limit: Int) async throws -> SamplePage<HKQuantitySample> {
        let descriptor = HKAnchoredObjectQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.bodyMass), predicate: Self.predicate(since: since))],
            anchor: anchor, limit: limit
        )
        let result = try await descriptor.result(for: store)
        return SamplePage(added: result.addedSamples, deleted: result.deletedObjects.map(\.uuid), anchor: result.newAnchor)
    }

    func workouts(anchor: HKQueryAnchor?, since: Date?, limit: Int) async throws -> SamplePage<HKWorkout> {
        let descriptor = HKAnchoredObjectQueryDescriptor(
            predicates: [.workout(Self.predicate(since: since))],
            anchor: anchor, limit: limit
        )
        let result = try await descriptor.result(for: store)
        return SamplePage(added: result.addedSamples, deleted: result.deletedObjects.map(\.uuid), anchor: result.newAnchor)
    }

    private static func predicate(since: Date?) -> NSPredicate? {
        since.map { HKQuery.predicateForSamples(withStart: $0, end: nil, options: []) }
    }
}
