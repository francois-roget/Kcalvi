import Domain
import Foundation
import Testing
@testable import Kcalvi

@MainActor
struct HealthSyncTests {
    private func environment(_ gateway: FakeHealthGateway) throws -> AppEnvironment {
        let env = try AppEnvironment(inMemory: true, healthGateway: gateway, healthDefaults: UserDefaults(suiteName: "test-\(UUID())")!)
        _ = try env.profiles.create(UserProfile(
            name: "A", dailyCalorieGoal: 1600, proteinGoal: 100, carbGoal: 160, fatGoal: 60,
            startWeight: 85, currentWeight: 85, targetWeight: 78, sex: .male, age: 40, height: 180, activityLevel: .light
        ))
        return env
    }

    /// The profile mirror is fed by the root view's stream: follow it until it has loaded.
    private func followProfile(_ env: AppEnvironment) async throws -> Task<Void, Never> {
        let task = Task { await env.observeProfile() }
        for _ in 0..<200 where !env.isLoaded { try await Task.sleep(for: .milliseconds(10)) }
        return task
    }

    @Test func `The switch is off by default and a sync does nothing`() async throws {
        let gateway = FakeHealthGateway.sample()
        let env = try environment(gateway)
        await env.health.sync()
        #expect(env.health.state == .off)
        #expect(try env.weights.all().isEmpty)
        #expect(await gateway.accessRequests == 0)
    }

    @Test func `Turning it on asks once, imports weight and workouts, and the current weight follows`() async throws {
        let gateway = FakeHealthGateway.sample()
        let env = try environment(gateway)
        let following = try await followProfile(env)
        defer { following.cancel() }
        await env.health.setEnabled(true)
        #expect(await gateway.accessRequests == 1)
        guard case .synced = env.health.state else { Issue.record("Expected synced, got \(env.health.state)"); return }
        #expect(try env.weights.all().map(\.weight) == [79.6])
        #expect(try env.profiles.current()?.currentWeight == 79.6)
        let activity = try #require(try env.activities.entries(on: Calendar.current.date(byAdding: .day, value: -1, to: Date())!).first)
        #expect(activity.name == "Course à pied")
        #expect(activity.caloriesBurned == 320)
        #expect(activity.source != nil)
    }

    @Test func `A second sync adds nothing`() async throws {
        let env = try environment(FakeHealthGateway.sample())
        await env.health.setEnabled(true)
        await env.health.sync()
        #expect(try env.weights.all().count == 1)
    }

    @Test func `Nothing received reads as no data`() async throws {
        let env = try environment(FakeHealthGateway())
        await env.health.setEnabled(true)
        #expect(env.health.state == .noData)
    }

    @Test func `A refused or failing read shows the error and nothing is imported`() async throws {
        let failure = DomainError.healthUnavailable(reason: "test")
        let env = try environment(FakeHealthGateway(failure: failure))
        await env.health.setEnabled(true)
        #expect(env.health.state == .failed(failure))
        #expect(try env.weights.all().isEmpty)
    }

    @Test func `Turning it off stops reading and keeps what was imported`() async throws {
        let env = try environment(FakeHealthGateway.sample())
        await env.health.setEnabled(true)
        await env.health.setEnabled(false)
        #expect(env.health.state == .off)
        #expect(try env.weights.all().count == 1)
    }

    @Test func `Erasing all data switches it off and forgets what came in`() async throws {
        let env = try environment(FakeHealthGateway.sample())
        await env.health.setEnabled(true)
        try env.eraseAllData()
        #expect(env.health.state == .off)
        #expect(!env.health.isEnabled)
        #expect(try env.weights.all().isEmpty)
    }

    @Test func `Every activity code has a French label`() {
        for code in ["running", "walking", "cycling", "swimming", "hiking", "yoga", "strength", "hiit", "dance", "rowing", "elliptical", "pilates", "tennis", "football", "basketball", "other"] {
            let name = HealthActivityName.text(for: code)
            #expect(!name.hasPrefix("health.activity"), "\(code) has no label")
        }
    }
}
