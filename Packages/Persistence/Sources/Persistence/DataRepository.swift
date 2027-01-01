import Domain
import Foundation
import SQLite3
import SwiftData

@MainActor
public protocol DataRepository {
    /// Deletes everything the app stores (profile, foods, recipes, diary, activities, weighings,
    /// badges, Apple Health imports) so onboarding can restart from scratch, then compacts the store
    /// file so the deleted content does not stay in its free pages. Irreversible: callers must
    /// confirm first.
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
        compactStoreFile()
    }

    /// Deleting rows leaves their bytes in the free pages of the SQLite file until they are reused.
    /// Checkpointing the write-ahead log and running `VACUUM` rewrites the file without them.
    /// Best effort: the rows are already gone, so a failure only leaves the file as it was.
    private func compactStoreFile() {
        guard let configuration = context.container.configurations.first, !configuration.isStoredInMemoryOnly else { return }
        var database: OpaquePointer?
        guard sqlite3_open_v2(configuration.url.path, &database, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else {
            sqlite3_close(database)
            return
        }
        defer { sqlite3_close(database) }
        sqlite3_busy_timeout(database, 2000)
        for statement in ["PRAGMA wal_checkpoint(TRUNCATE)", "VACUUM", "PRAGMA wal_checkpoint(TRUNCATE)"] {
            sqlite3_exec(database, statement, nil, nil, nil)
        }
    }

    private func erase<M: PersistentModel>(_ type: M.Type) throws(DomainError) {
        for record in try context.fetchOrThrow(FetchDescriptor<M>()) { context.delete(record) }
    }
}
