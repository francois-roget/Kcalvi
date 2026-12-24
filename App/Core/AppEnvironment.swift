import Domain
import Persistence
import SwiftData
import SwiftUI

/// Composition root: owns the SwiftData container and the repositories, and
/// mirrors the (single) profile so the root view can gate on onboarding.
@MainActor @Observable
final class AppEnvironment {
    let foods: any FoodRepository
    let recipes: any RecipeRepository
    let diary: any DiaryRepository
    let activities: any ActivityRepository
    let weights: any WeightRepository
    let profiles: any ProfileRepository

    private(set) var profile: UserProfile?
    private(set) var isLoaded = false

    @ObservationIgnored private let container: ModelContainer

    init(inMemory: Bool = false) throws {
        container = try PersistenceStack.makeContainer(inMemory: inMemory)
        let context = container.mainContext
        foods = LocalFoodRepository(context: context)
        recipes = LocalRecipeRepository(context: context)
        diary = LocalDiaryRepository(context: context)
        activities = LocalActivityRepository(context: context)
        weights = LocalWeightRepository(context: context)
        profiles = LocalProfileRepository(context: context)
    }

    /// Follows the profile for the lifetime of the calling task.
    func observeProfile() async {
        for await value in profiles.observe() {
            profile = value
            isLoaded = true
        }
    }

    /// The profile's current weight follows the latest weighing, so goals and estimates that read
    /// it stay current. Call after any weighing is added, edited or deleted.
    func syncCurrentWeight() throws(DomainError) {
        guard var updated = profile, let latest = try weights.all().first, updated.currentWeight != latest.weight else { return }
        updated.currentWeight = latest.weight
        _ = try profiles.update(updated)
    }

    /// A weighing draft that starts from the latest weighing (or the profile's weight).
    func weightFormModel() -> WeightFormModel {
        let latest = (try? weights.all())?.first?.weight
        return WeightFormModel(initial: latest ?? profile?.currentWeight ?? 70, previous: latest)
    }

    /// In-memory environment for previews and tests.
    static func preview(profile: UserProfile? = nil) -> AppEnvironment {
        // An in-memory container cannot fail in practice; a crash here is a programmer error.
        let env = try! AppEnvironment(inMemory: true) // swiftlint:disable:this force_try
        if let profile { _ = try? env.profiles.create(profile) }
        return env
    }
}
