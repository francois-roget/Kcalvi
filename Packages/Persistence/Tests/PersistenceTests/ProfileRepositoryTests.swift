import Domain
import Foundation
import Testing
@testable import Persistence

@MainActor
struct ProfileRepositoryTests {
    let store: TestStore
    let profiles: LocalProfileRepository

    init() throws {
        store = try TestStore()
        profiles = LocalProfileRepository(context: store.context)
    }

    @Test func `There is no profile until onboarding creates one`() throws {
        #expect(try profiles.current() == nil)
        let created = try profiles.create(makeProfile())
        #expect(try profiles.current() == created)
        #expect(created.sex == .male)
        #expect(created.activityLevel == .light)
    }

    @Test func `A second profile is refused`() throws {
        _ = try profiles.create(makeProfile())
        #expect(throws: DomainError.profileAlreadyExists) { try profiles.create(makeProfile()) }
        #expect(try store.count(UserProfileModel.self) == 1)
    }

    @Test func `Updates the single profile`() throws {
        var profile = try profiles.create(makeProfile())
        profile.currentWeight = 78.5
        profile.dailyCalorieGoal = 1850
        let updated = try profiles.update(profile)
        #expect(updated.currentWeight == 78.5)
        #expect(try profiles.current()?.dailyCalorieGoal == 1850)
    }

    @Test func `Updating without a profile reports not found`() {
        #expect(throws: DomainError.notFound(entity: "UserProfile")) { try profiles.update(makeProfile()) }
    }

    @Test func `Reset deletes the profile so onboarding can restart`() throws {
        _ = try profiles.create(makeProfile())
        try profiles.reset()
        #expect(try profiles.current() == nil)
        _ = try profiles.create(makeProfile())
    }

    @Test func `Observing emits nil, then the created profile`() async throws {
        var iterator = profiles.observe().makeAsyncIterator()
        let first = await iterator.next()
        #expect(first == .some(nil))

        let created = try profiles.create(makeProfile())
        let second = await iterator.next()
        #expect(second == .some(created))
    }
}
