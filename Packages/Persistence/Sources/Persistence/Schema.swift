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

/// Sprint 9: adds the local log of searches that found nothing. A new entity only, so the
/// migration is lightweight.
enum SchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    static var models: [any PersistentModel.Type] { SchemaV1.models + [EmptySearchModel.self] }
}

enum KcalviMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self, SchemaV2.self] }
    static var stages: [MigrationStage] { [.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self)] }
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
        return try makeContainer(configuration: configuration)
    }

    /// The container for an explicit store location (the migration test opens an old file with it).
    @MainActor
    static func makeContainer(configuration: ModelConfiguration) throws -> ModelContainer {
        try ModelContainer(
            for: Schema(versionedSchema: SchemaV2.self),
            migrationPlan: KcalviMigrationPlan.self,
            configurations: configuration
        )
    }
}
