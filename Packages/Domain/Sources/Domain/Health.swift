import Foundation

// Apple Health, read only (version 1.1). Everything here is a plain value or a pure function:
// the HealthKit code itself lives in its own package and talks to the rest through
// `HealthRepository`. Domain never imports HealthKit.

/// The `source` marker of an entry imported from Apple Health: `"health:<sample uuid>"`.
/// It makes the import idempotent (the same sample is never added twice) and lets a deletion
/// in Health remove exactly the entries it created, never a hand-made one.
public enum HealthSource {
    public static let prefix = "health:"

    public static func make(_ sampleID: UUID) -> String {
        prefix + sampleID.uuidString
    }

    /// The sample id of a Health marker; nil for a hand-made entry, another source or a malformed marker.
    public static func sampleID(from source: String?) -> UUID? {
        guard let source, source.hasPrefix(prefix) else { return nil }
        return UUID(uuidString: String(source.dropFirst(prefix.count)))
    }
}

/// A body-mass sample read from Apple Health.
public struct HealthWeightSample: Sendable, Equatable {
    public var id: UUID
    public var date: Date
    public var kilograms: Double

    public init(id: UUID, date: Date, kilograms: Double) {
        self.id = id
        self.date = date
        self.kilograms = kilograms
    }

    /// The weight entry for this sample, or nil when the value is not a usable weight
    /// (the same bounds as a hand-typed weight, `assertValidWeight`).
    public func makeWeightEntry() -> WeightEntry? {
        guard case .success = assertValidWeight(kilograms) else { return nil }
        return WeightEntry(date: date, weight: kilograms, source: HealthSource.make(id))
    }
}

/// A workout read from Apple Health.
public struct HealthWorkoutSample: Sendable, Equatable {
    public var id: UUID
    public var start: Date
    public var durationMinutes: Double
    /// Active energy of the workout itself; nil when Health has none. The daily active energy
    /// is never used: it would count the same effort twice in the budget.
    public var activeEnergyKcal: Double?
    /// Stable code of the workout type (for example "running"), never displayed as is.
    public var activity: String

    public init(id: UUID, start: Date, durationMinutes: Double, activeEnergyKcal: Double?, activity: String) {
        self.id = id
        self.start = start
        self.durationMinutes = durationMinutes
        self.activeEnergyKcal = activeEnergyKcal
        self.activity = activity
    }

    /// The activity entry for this workout. `name` is the displayed label, supplied by the app
    /// from the String Catalog (Domain holds no user text). Nil when the duration is not usable.
    /// Missing or invalid energy counts as 0 kcal: the session is listed, the budget is unchanged.
    public func makeActivityEntry(name: String) -> ActivityEntry? {
        guard durationMinutes.isFinite, durationMinutes > 0 else { return nil }
        let kcal = activeEnergyKcal.flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? 0
        return ActivityEntry(
            date: start, name: name, durationMinutes: durationMinutes, caloriesBurned: kcal,
            source: HealthSource.make(id)
        )
    }
}

/// One weight per calendar day. Apple Health wins over a hand-made entry (owner decision,
/// 31 December 2026), without destroying it: the inputs are untouched, so the hand-made value
/// is shown again the day the Health value disappears. Within one source the latest entry wins.
/// Returns the chosen entries, oldest day first.
public func resolveDailyWeights(manual: [WeightEntry], health: [WeightEntry], calendar: Calendar = .current) -> [WeightEntry] {
    func latestPerDay(_ entries: [WeightEntry]) -> [Date: WeightEntry] {
        var result: [Date: WeightEntry] = [:]
        for entry in entries {
            let day = calendar.startOfDay(for: entry.date)
            if let current = result[day], current.date >= entry.date { continue }
            result[day] = entry
        }
        return result
    }
    let fromHealth = latestPerDay(health)
    let merged = latestPerDay(manual).merging(fromHealth) { _, healthEntry in healthEntry }
    return merged.sorted { $0.key < $1.key }.map(\.value)
}

/// Opaque sync positions, one per sample type (an archived `HKQueryAnchor`). Nil means the
/// first import: the implementation bounds it (12 months of weight, 90 days of workouts).
public struct HealthAnchors: Sendable, Equatable {
    public var weight: Data?
    public var workout: Data?

    public init(weight: Data? = nil, workout: Data? = nil) {
        self.weight = weight
        self.workout = workout
    }
}

/// What changed in Apple Health since the given anchors.
public struct HealthChanges: Sendable, Equatable {
    public var weights: [HealthWeightSample]
    public var workouts: [HealthWorkoutSample]
    /// Ids of samples deleted in Health, to match against `HealthSource.sampleID(from:)`.
    public var deleted: [UUID]
    public var anchors: HealthAnchors

    public init(weights: [HealthWeightSample] = [], workouts: [HealthWorkoutSample] = [], deleted: [UUID] = [], anchors: HealthAnchors = HealthAnchors()) {
        self.weights = weights
        self.workouts = workouts
        self.deleted = deleted
        self.anchors = anchors
    }
}

/// Read-only access to Apple Health. Implemented by the HealthKit package; tests use a fake.
public protocol HealthRepository: Sendable {
    /// New and deleted samples since `anchors`, with the anchors to keep for next time.
    /// Fails with `.healthUnavailable` when Health cannot be read.
    func changes(since anchors: HealthAnchors) async throws(DomainError) -> HealthChanges
}
