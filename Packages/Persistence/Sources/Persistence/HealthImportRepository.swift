import Domain
import Foundation
import SwiftData

/// What one import changed, so the app can refresh what depends on it.
public struct HealthImportResult: Sendable, Equatable {
    public var addedWeights = 0
    public var addedWorkouts = 0
    public var removedWeights = 0
    public var removedWorkouts = 0
    /// Local days (start of day) whose activities changed: the badges of those days are recomputed,
    /// as for a hand-made activity.
    public var activityDays: Set<Date> = []

    public var changedWeights: Bool { addedWeights + removedWeights > 0 }
    public var isEmpty: Bool { addedWeights + addedWorkouts + removedWeights + removedWorkouts == 0 }
}

/// Writes what Apple Health returned into the local store. Read only towards Health: nothing is
/// ever written back to it.
@MainActor
public protocol HealthImportRepository {
    /// Where the last import stopped; empty before the first one.
    func anchors() throws(DomainError) -> HealthAnchors
    /// Adds the new samples, removes the entries of deleted samples, and keeps the new anchors, all
    /// in one save: the anchors only move when the import went through. Running it twice with the
    /// same changes gives the same rows. `activityName` is the displayed label of a workout (the
    /// app reads it from the String Catalog; Domain holds no user text).
    func apply(_ changes: HealthChanges, activityName: (HealthWorkoutSample) -> String) throws(DomainError) -> HealthImportResult
}

@MainActor
public final class LocalHealthImportRepository: HealthImportRepository {
    private let context: ModelContext
    private let calendar: Calendar
    private let now: @MainActor () -> Date

    public init(context: ModelContext, calendar: Calendar = .current, now: @escaping @MainActor () -> Date = { Date() }) {
        self.context = context
        self.calendar = calendar
        self.now = now
    }

    public func anchors() throws(DomainError) -> HealthAnchors {
        guard let state = try syncState() else { return HealthAnchors() }
        return HealthAnchors(weight: state.weightAnchor, workout: state.workoutAnchor)
    }

    public func apply(_ changes: HealthChanges, activityName: (HealthWorkoutSample) -> String) throws(DomainError) -> HealthImportResult {
        var weights = try importedRows(WeightEntryModel.self)
        var activities = try importedRows(ActivityEntryModel.self)
        var result = HealthImportResult()

        for sample in changes.weights {
            guard let entry = sample.makeWeightEntry(), let source = entry.source, weights[source] == nil else { continue }
            let row = WeightEntryModel(entry)
            context.insert(row)
            weights[source] = row
            result.addedWeights += 1
        }
        for sample in changes.workouts {
            guard var entry = sample.makeActivityEntry(name: activityName(sample)), let source = entry.source, activities[source] == nil else { continue }
            // Like a hand-made activity, it belongs to a day rather than an instant.
            entry.date = calendar.startOfDay(for: entry.date)
            let row = ActivityEntryModel(entry)
            context.insert(row)
            activities[source] = row
            result.addedWorkouts += 1
            result.activityDays.insert(entry.date)
        }
        for id in changes.deleted {
            let source = HealthSource.make(id)
            if let row = weights.removeValue(forKey: source) {
                context.delete(row)
                result.removedWeights += 1
            }
            if let row = activities.removeValue(forKey: source) {
                result.activityDays.insert(row.date)
                context.delete(row)
                result.removedWorkouts += 1
            }
        }

        let state = try syncState() ?? makeSyncState()
        state.weightAnchor = changes.anchors.weight ?? state.weightAnchor
        state.workoutAnchor = changes.anchors.workout ?? state.workoutAnchor
        state.lastSync = now()
        try context.saveOrRollback()
        return result
    }

    // MARK: - Private

    /// The rows that came from Health, by their `source` marker.
    private func importedRows<M: PersistentModel & HealthSourced>(_ type: M.Type) throws(DomainError) -> [String: M] {
        var rows: [String: M] = [:]
        for row in try context.fetchOrThrow(FetchDescriptor<M>()) {
            if let source = row.source, HealthSource.sampleID(from: source) != nil { rows[source] = row }
        }
        return rows
    }

    private func syncState() throws(DomainError) -> HealthSyncStateModel? {
        try context.fetchOrThrow(FetchDescriptor<HealthSyncStateModel>()).first
    }

    private func makeSyncState() -> HealthSyncStateModel {
        let state = HealthSyncStateModel()
        context.insert(state)
        return state
    }
}

/// A stored entry that may carry an Apple Health marker.
protocol HealthSourced {
    var source: String? { get }
}

extension WeightEntryModel: HealthSourced {}
extension ActivityEntryModel: HealthSourced {}
