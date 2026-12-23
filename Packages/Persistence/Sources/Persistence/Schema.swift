import Foundation
import SwiftData

/// Every schema change must ship as a new `VersionedSchema` plus a migration stage in
/// `KcalviMigrationPlan`, even during development (immutable history, RM16, forbids
/// "reset the store" shortcuts once real data exists).
enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [
            UserProfileModel.self, FoodModel.self, FoodPortionModel.self, RecipeModel.self,
            RecipeIngredientModel.self, DiaryEntryModel.self, ActivityEntryModel.self,
            WeightEntryModel.self, BadgeModel.self,
        ]
    }
}

enum KcalviMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

public enum PersistenceStack {
    /// The app's container. `inMemory` is for tests and previews.
    @MainActor
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        // In-memory stores are keyed by name: a unique name per container keeps concurrent
        // containers (parallel tests, previews) from sharing or clobbering one store.
        let configuration =
            inMemory
            ? ModelConfiguration(UUID().uuidString, isStoredInMemoryOnly: true)
            : ModelConfiguration()
        return try ModelContainer(
            for: Schema(versionedSchema: SchemaV1.self),
            migrationPlan: KcalviMigrationPlan.self,
            configurations: configuration
        )
    }
}
