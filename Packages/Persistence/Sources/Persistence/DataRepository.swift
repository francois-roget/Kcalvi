import Domain
import Foundation
import SwiftData

@MainActor
public protocol DataRepository {
    /// Deletes everything the app stores (profile, foods, recipes, diary, activities, weighings,
    /// badges) so onboarding can restart from scratch. Irreversible: callers must confirm first.
    func eraseAll() throws(DomainError)
}

@MainActor
public final class LocalDataRepository: DataRepository {
    private let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    public func eraseAll() throws(DomainError) {
        // Object by object, not `delete(model:)`: a batch delete bypasses relationship rules and
        // fails on models with mandatory inverses (recipe ingredients). One save at the end, so
        // the app never observes a half-erased store.
        try erase(DiaryEntryModel.self)
        try erase(ActivityEntryModel.self)
        try erase(WeightEntryModel.self)
        try erase(BadgeModel.self)
        try erase(RecipeModel.self)  // cascades to its ingredients
        try erase(FoodModel.self)  // cascades to its portions
        try erase(UserProfileModel.self)
        try erase(EmptySearchModel.self)
        try erase(HealthSyncStateModel.self)
        try context.saveOrRollback()
    }

    private func erase<M: PersistentModel>(_ type: M.Type) throws(DomainError) {
        for record in try context.fetchOrThrow(FetchDescriptor<M>()) { context.delete(record) }
    }
}
