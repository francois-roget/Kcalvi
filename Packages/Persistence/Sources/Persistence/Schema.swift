import Foundation
import SwiftData

// Every schema change must ship as a new `VersionedSchema` plus a migration stage in
// `KcalviMigrationPlan`, even during development (immutable history, RM16, forbids
// "reset the store" shortcuts once real data exists). A change to an existing model also
// needs a frozen copy of its previous shape in the older schemas (see `LegacyModels`).

/// The weight and activity models as they were before Apple Health (no `source`). SchemaV1 and
/// SchemaV2 keep using these frozen copies: stores already written by builds 1 to 5 have this
/// shape, and a migration needs the old shape to recognise them.
enum LegacyModels {
    @Model
    final class ActivityEntryModel {
        @Attribute(.unique) var id: UUID
        var date: Date
        var name: String
        var durationMinutes: Double
        var caloriesBurned: Double
        var notes: String?

        init(id: UUID, date: Date, name: String, durationMinutes: Double, caloriesBurned: Double, notes: String? = nil) {
            self.id = id
            self.date = date
            self.name = name
            self.durationMinutes = durationMinutes
            self.caloriesBurned = caloriesBurned
            self.notes = notes
        }
    }

    @Model
    final class WeightEntryModel {
        @Attribute(.unique) var id: UUID
        var date: Date
        var weight: Double
        var notes: String?

        init(id: UUID, date: Date, weight: Double, notes: String? = nil) {
            self.id = id
            self.date = date
            self.weight = weight
            self.notes = notes
        }
    }
}

enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [
            UserProfileModel.self, FoodModel.self, FoodPortionModel.self, RecipeModel.self,
            RecipeIngredientModel.self, DiaryEntryModel.self, LegacyModels.ActivityEntryModel.self,
            LegacyModels.WeightEntryModel.self, BadgeModel.self,
        ]
    }
}

/// Sprint 9: adds the local log of searches that found nothing. A new entity only, so the
/// migration is lightweight.
enum SchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    static var models: [any PersistentModel.Type] { SchemaV1.models + [EmptySearchModel.self] }
}

/// Version 1.1: Apple Health. `source` on weights and activities (optional, so existing rows
/// keep nil) and the sync state. Lightweight again.
enum SchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [
            UserProfileModel.self, FoodModel.self, FoodPortionModel.self, RecipeModel.self,
            RecipeIngredientModel.self, DiaryEntryModel.self, ActivityEntryModel.self,
            WeightEntryModel.self, BadgeModel.self, EmptySearchModel.self, HealthSyncStateModel.self,
        ]
    }
}

enum KcalviMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self, SchemaV2.self, SchemaV3.self] }
    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self),
            .lightweight(fromVersion: SchemaV2.self, toVersion: SchemaV3.self),
        ]
    }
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
            for: Schema(versionedSchema: SchemaV3.self),
            migrationPlan: KcalviMigrationPlan.self,
            configurations: configuration
        )
    }
}
