import Domain
import Foundation
import HealthKit

/// Reads body weight and workouts from Apple Health, read only. Nothing is ever written back.
public actor HealthKitRepository: HealthRepository {
    /// Samples read per query: a large history is read batch by batch, never all at once.
    static let batchSize = 500
    /// First import only: how far back it goes.
    static let weightWindowMonths = 12
    static let workoutWindowDays = 90
    /// Safety stop if an anchor ever failed to advance.
    private static let maxBatches = 1000

    private let reader: any SampleReader
    private let now: @Sendable () -> Date

    public init() {
        self.init(reader: StoreReader(store: HKHealthStore()), now: { Date() })
    }

    init(reader: any SampleReader, now: @escaping @Sendable () -> Date) {
        self.reader = reader
        self.now = now
    }

    /// Asks to read body mass, workouts and active energy. Call it when the user turns the sync on.
    /// iOS does not say whether reading was refused: a refusal just returns no data.
    public func requestAccess() async throws(DomainError) {
        try checkAvailable()
        try await wrap { try await reader.requestAccess() }
    }

    public func changes(since anchors: HealthAnchors) async throws(DomainError) -> HealthChanges {
        try checkAvailable()
        let start = now()
        let calendar = Calendar(identifier: .gregorian)
        return try await wrap {
            // The first import (no anchor) is bounded; later reads are not, so a sample added late
            // with an old date is still read.
            let weightAnchor = AnchorCoding.decode(anchors.weight)
            let workoutAnchor = AnchorCoding.decode(anchors.workout)
            let weightSince = weightAnchor == nil ? calendar.date(byAdding: .month, value: -Self.weightWindowMonths, to: start) : nil
            let workoutSince = workoutAnchor == nil ? calendar.date(byAdding: .day, value: -Self.workoutWindowDays, to: start) : nil

            let weights = try await readAll(from: weightAnchor) { anchor in
                try await self.reader.bodyMass(anchor: anchor, since: weightSince, limit: Self.batchSize)
            }
            let workouts = try await readAll(from: workoutAnchor) { anchor in
                try await self.reader.workouts(anchor: anchor, since: workoutSince, limit: Self.batchSize)
            }
            return HealthChanges(
                weights: weights.samples.map(\.weightSample),
                workouts: workouts.samples.map(\.workoutSample),
                deleted: weights.deleted + workouts.deleted,
                anchors: HealthAnchors(weight: weights.anchor.flatMap(AnchorCoding.encode), workout: workouts.anchor.flatMap(AnchorCoding.encode))
            )
        }
    }

    // MARK: - Private

    private struct Collected<Sample: Sendable> {
        var samples: [Sample] = []
        var deleted: [UUID] = []
        var anchor: HKQueryAnchor?
    }

    /// Reads batch after batch until one returns nothing new and nothing deleted.
    private func readAll<Sample: Sendable>(
        from start: HKQueryAnchor?, page: (HKQueryAnchor?) async throws -> SamplePage<Sample>
    ) async throws -> Collected<Sample> {
        var collected = Collected<Sample>(anchor: start)
        for _ in 0..<Self.maxBatches {
            let batch = try await page(collected.anchor)
            collected.samples += batch.added
            collected.deleted += batch.deleted
            collected.anchor = batch.anchor
            if batch.added.isEmpty && batch.deleted.isEmpty { break }
        }
        return collected
    }

    private func checkAvailable() throws(DomainError) {
        guard reader.isAvailable else { throw .healthUnavailable(reason: "Health data is not available on this device") }
    }

    /// Any HealthKit failure becomes the Domain error; no HealthKit type leaves this module.
    private func wrap<T>(_ body: () async throws -> T) async throws(DomainError) -> T {
        do {
            return try await body()
        } catch let error as DomainError {
            throw error
        } catch {
            throw .healthUnavailable(reason: String(describing: error))
        }
    }
}
