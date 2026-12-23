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
        profiles = LocalProfileRepository(context: context)
    }

    /// Follows the profile for the lifetime of the calling task.
    func observeProfile() async {
        for await value in profiles.observe() {
            profile = value
            isLoaded = true
        }
    }

    /// In-memory environment for previews and tests.
    static func preview(profile: UserProfile? = nil) -> AppEnvironment {
        // An in-memory container cannot fail in practice; a crash here is a programmer error.
        let env = try! AppEnvironment(inMemory: true) // swiftlint:disable:this force_try
        if let profile { _ = try? env.profiles.create(profile) }
        return env
    }
}
