import Domain
import Foundation

/// A scripted Health source for tests and the `-fake-health` debug launch argument: it returns
/// `changes` once, then nothing new (like an anchored query that is up to date).
actor FakeHealthGateway: HealthGateway {
    private var pending: HealthChanges
    private let failure: DomainError?
    private(set) var accessRequests = 0

    init(changes: HealthChanges = HealthChanges(), failure: DomainError? = nil) {
        pending = changes
        self.failure = failure
    }

    func requestAccess() async throws(DomainError) {
        accessRequests += 1
        if let failure { throw failure }
    }

    func changes(since anchors: HealthAnchors) async throws(DomainError) -> HealthChanges {
        if let failure { throw failure }
        defer { pending = HealthChanges(anchors: pending.anchors) }
        return pending
    }

    /// A weighing and a workout from "yesterday", for the UI test and screenshots.
    static func sample(now: Date = Date()) -> FakeHealthGateway {
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now) ?? now
        return FakeHealthGateway(changes: HealthChanges(
            weights: [HealthWeightSample(id: UUID(), date: yesterday, kilograms: 79.6)],
            workouts: [HealthWorkoutSample(id: UUID(), start: yesterday, durationMinutes: 40, activeEnergyKcal: 320, activity: "running")],
            anchors: HealthAnchors(weight: Data([1]), workout: Data([2]))
        ))
    }
}
