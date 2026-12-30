import Domain
import Foundation
import GRDB

/// The embedded Ciqual database, opened read-only on first use and off the main actor.
public actor FoodReferenceStore: FoodReferenceRepository {
    /// Schema version this code understands; the builder writes it to `PRAGMA user_version`.
    public static let supportedSchemaVersion = 1

    private let databaseURL: URL?
    private var queue: DatabaseQueue?

    public init(databaseURL: URL) {
        self.databaseURL = databaseURL
    }

    /// The database shipped in this package's resources. A missing resource is reported as
    /// `.referenceUnavailable` on first use, not at construction.
    public static func bundled() -> FoodReferenceStore {
        FoodReferenceStore(optionalURL: Bundle.module.url(forResource: "ciqual", withExtension: "sqlite"))
    }

    private init(optionalURL: URL?) {
        self.databaseURL = optionalURL
    }

    // MARK: - FoodReferenceRepository

    public func search(_ query: String, limit: Int) async throws(DomainError) -> [ReferenceFood] {
        guard limit > 0, let match = SearchQuery.match(for: query) else { return [] }
        return try await read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                    SELECT f.id, f.name_fr, f.name_norm, f.popularity, bm25(food_fts, 10.0, 5.0) AS relevance,
                           (SELECT group_concat(alias, '|') FROM food_alias WHERE food_id = f.id) AS aliases
                    FROM food_fts JOIN food f ON f.id = food_fts.rowid
                    WHERE food_fts MATCH ?
                    """,
                arguments: [match]
            )
            let candidates = rows.map {
                SearchCandidate(
                    id: $0["id"], name: $0["name_fr"], normalizedName: $0["name_norm"],
                    popularity: $0["popularity"],
                    aliases: ($0["aliases"] as String?)?.split(separator: "|").map(String.init) ?? [],
                    relevance: $0["relevance"]
                )
            }
            let best = SearchRanking.rank(candidates, for: query).prefix(limit).map(\.id)
            return try Self.foods(ids: best, in: db)
        }
    }

    public func find(id: Int) async throws(DomainError) -> ReferenceFood {
        let found = try await read { db in try Self.foods(ids: [id], in: db) }
        guard let food = found.first else { throw .notFound(entity: "ReferenceFood") }
        return food
    }

    public func edition() async throws(DomainError) -> ReferenceEdition {
        try await read { db in
            var meta: [String: String] = [:]
            for row in try Row.fetchAll(db, sql: "SELECT key, value FROM reference_meta") {
                meta[row["key"]] = row["value"]
            }
            guard let name = meta["dataset_name"], let edition = meta["dataset_edition"], let date = meta["dataset_date"],
                  let source = meta["dataset_source"], let count = meta["food_count"].flatMap(Int.init)
            else { throw ReferenceDataError.incompleteMetadata }
            return ReferenceEdition(name: name, edition: edition, date: date, sourceURL: source, foodCount: count)
        }
    }

    // MARK: - Database access

    private func database() throws(DomainError) -> DatabaseQueue {
        if let queue { return queue }
        guard let databaseURL, FileManager.default.fileExists(atPath: databaseURL.path) else {
            throw .referenceUnavailable(reason: "database file not found")
        }
        do {
            var configuration = Configuration()
            configuration.readonly = true
            let opened = try DatabaseQueue(path: databaseURL.path, configuration: configuration)
            let version = try opened.read { try Int.fetchOne($0, sql: "PRAGMA user_version") } ?? 0
            guard version == Self.supportedSchemaVersion else {
                throw DomainError.referenceCorrupt(reason: "schema version \(version), expected \(Self.supportedSchemaVersion)")
            }
            queue = opened
            return opened
        } catch let error as DomainError {
            throw error
        } catch {
            throw .referenceUnavailable(reason: String(describing: error))
        }
    }

    private func read<T: Sendable>(_ body: @escaping @Sendable (Database) throws -> T) async throws(DomainError) -> T {
        let queue = try database()
        do {
            return try await queue.read(body)
        } catch {
            throw .referenceCorrupt(reason: String(describing: error))
        }
    }

    // MARK: - Hydration

    /// Foods with nutrients and portions, in the order of `ids`; unknown ids are skipped.
    private static func foods(ids: [Int], in db: Database) throws -> [ReferenceFood] {
        guard !ids.isEmpty else { return [] }
        let marks = databaseQuestionMarks(count: ids.count)
        let arguments = StatementArguments(ids)

        var foods: [Int: ReferenceFood] = [:]
        for row in try Row.fetchAll(
            db,
            sql: """
                SELECT f.id, f.source, f.source_id, f.name_fr, g.name_fr AS group_name
                FROM food f LEFT JOIN food_group g ON g.code = f.group_code
                WHERE f.id IN (\(marks))
                """,
            arguments: arguments
        ) {
            let id: Int = row["id"]
            foods[id] = ReferenceFood(
                id: id, source: row["source"], sourceID: row["source_id"], name: row["name_fr"],
                groupName: row["group_name"], nutrients: [:]
            )
        }

        for row in try Row.fetchAll(
            db, sql: "SELECT food_id, nutrient, value, qualifier FROM food_nutrient WHERE food_id IN (\(marks))",
            arguments: arguments
        ) {
            let foodID: Int = row["food_id"]
            let key: String = row["nutrient"]
            let qualifier: String = row["qualifier"]
            guard let nutrient = ReferenceNutrient(rawValue: key),
                  let kind = NutrientQualifier(rawValue: qualifier),
                  let value = NutrientValue(qualifier: kind, value: row["value"])
            else { throw ReferenceDataError.invalidNutrient(foodID: foodID, nutrient: key) }
            foods[foodID]?.nutrients[nutrient] = value
        }

        for row in try Row.fetchAll(
            db,
            sql: "SELECT food_id, label, grams FROM food_portion WHERE food_id IN (\(marks)) ORDER BY food_id, is_default DESC, id",
            arguments: arguments
        ) {
            let foodID: Int = row["food_id"]
            foods[foodID]?.portions.append(ReferencePortion(label: row["label"], grams: row["grams"]))
        }
        return ids.compactMap { foods[$0] }
    }
}

enum ReferenceDataError: Error {
    case incompleteMetadata
    case invalidNutrient(foodID: Int, nutrient: String)
}
