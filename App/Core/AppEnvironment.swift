import Domain
import Health
import Persistence
import Reference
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
    let badges: any BadgeRepository
    let data: any DataRepository
    /// Searches that found nothing, kept on the device only (Q9).
    let searchLog: any SearchLogRepository
    /// Read-only Ciqual database; chosen foods are copied into `foods`, never referenced (D4).
    let reference: any FoodReferenceRepository
    /// Apple Health, read only and foreground only (switch off by default).
    let health: HealthSync

    private(set) var profile: UserProfile?
    private(set) var isLoaded = false
    /// Badges added by the latest write; the root view turns them into a toast.
    private(set) var lastEarned: [Badge] = []

    @ObservationIgnored private let container: ModelContainer


    init(
        inMemory: Bool = false, reference: any FoodReferenceRepository = FoodReferenceStore.bundled(),
        healthGateway: (any HealthGateway)? = nil, healthDefaults: UserDefaults = .standard
    ) throws {
        self.reference = reference
        container = try PersistenceStack.makeContainer(inMemory: inMemory)
        let context = container.mainContext
        foods = LocalFoodRepository(context: context)
        recipes = LocalRecipeRepository(context: context)
        let diaryRepository = LocalDiaryRepository(context: context)
        let activityRepository = LocalActivityRepository(context: context)
        diary = diaryRepository
        activities = activityRepository
        weights = LocalWeightRepository(context: context)
        profiles = LocalProfileRepository(context: context)
        badges = LocalBadgeRepository(context: context)
        data = LocalDataRepository(context: context)

        searchLog = LocalSearchLogRepository(context: context)
        health = HealthSync(
            gateway: healthGateway ?? Self.defaultHealthGateway(),
            importer: LocalHealthImportRepository(context: context), defaults: healthDefaults
        )
        // Badges follow the data (technical specs 8.3): every diary or activity write refreshes
        // the weeks it touched, from this single place.
        diaryRepository.onDaysChanged = { [weak self] in self?.reconcileBadges(for: $0) }

        activityRepository.onDaysChanged = { [weak self] in self?.reconcileBadges(for: $0) }
        health.onImported = { [weak self] in self?.healthImported($0) }
    }

    private static func defaultHealthGateway() -> any HealthGateway {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-fake-health") { return FakeHealthGateway.sample() }
        #endif
        return HealthKitRepository()
    }

    /// After an import: the profile's weight follows the latest weighing and the badges of the
    /// days that got activities are recomputed, as for a hand-made entry.
    private func healthImported(_ result: HealthImportResult) {
        if result.changedWeights { try? syncCurrentWeight() }
        if !result.activityDays.isEmpty { reconcileBadges(for: result.activityDays) }
    }

    /// Recomputes the badges of the weeks containing `days`, and remembers the new ones.
    func reconcileBadges(for days: Set<Date>) {
        guard let goal = (try? profiles.current())?.dailyCalorieGoal else { return }
        var added: [Badge] = []
        for weekStart in Set(days.map { weekBoundaries(containing: $0).start }) {
            if let new = try? badges.reconcile(weekContaining: weekStart, dailyGoal: goal, today: Date()) { added += new }
        }
        if !added.isEmpty { lastEarned = added }
    }

    /// At launch: the week that just ended may have earned its weekly badges.
    func reconcileRecentBadges() {
        let now = Date()
        reconcileBadges(for: [now, Calendar.current.date(byAdding: .day, value: -7, to: now) ?? now])
    }

    /// Moves the daily goal by `steps` x 50 kcal and refreshes the badges the new goal may change.
    /// Macros that still equal the suggested ones (automatic mode of the goals screen) follow the
    /// new goal; macros set by hand are left alone.
    func adjustDailyGoal(steps: Int) throws(DomainError) {
        // Read from the store, not the observed mirror, which lags a tap behind.
        guard var updated = try profiles.current() else { return }
        let followsSuggestion = updated.hasSuggestedMacros
        updated.dailyCalorieGoal = adjustedDailyGoal(updated.dailyCalorieGoal, steps: steps)
        if followsSuggestion {
            let macros = calculateSuggestedMacros(dailyCalorieGoal: updated.dailyCalorieGoal, currentWeightKg: updated.currentWeight)
            updated.proteinGoal = macros.protein
            updated.carbGoal = macros.carbs
            updated.fatGoal = macros.fat
        }
        _ = try profiles.update(updated)
        reconcileRecentBadges()
    }

    /// Copies a reference food into the user library once: a copy already there (same source, not
    /// archived) is returned instead of a duplicate.
    @discardableResult
    func addToLibrary(_ food: Food) throws(DomainError) -> Food {
        if let source = food.source, let existing = try foods.findBySource(source) { return existing }
        return try foods.create(food)
    }

    /// Erases every stored record; the profile going away sends the root view back to onboarding.
    func eraseAllData() throws(DomainError) {
        try data.eraseAll()
        health.reset()
        lastEarned = []
    }

    /// F23: consecutive days with something encoded.
    func currentStreak() -> Streak {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        let days = (try? diary.daysWithEntries(from: .distantPast, to: tomorrow)) ?? []
        return calculateStreak(loggedDays: days, today: Date())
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

    /// In-memory environment for previews and tests. Only previews and tests call it (the force-try
    /// is never reached by app code), but `#Preview` blocks are compiled in Release too.
    static func preview(profile: UserProfile? = nil) -> AppEnvironment {
        // An in-memory container cannot fail in practice; a crash here is a programmer error.
        let env = try! AppEnvironment(inMemory: true, healthGateway: FakeHealthGateway(), healthDefaults: UserDefaults(suiteName: "preview-\(UUID())")!) // swiftlint:disable:this force_try
        if let profile { _ = try? env.profiles.create(profile) }
        return env
    }
}
