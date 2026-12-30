import Domain
import Foundation
import GRDB

/// Schema version written to `PRAGMA user_version`. The app refuses a newer one.
public let referenceSchemaVersion = 1

public struct ReferenceBuilder {
    public init() {}

    /// Converts the Ciqual export in `inputDirectory` into a SQLite file at `output`.
    /// The file is built beside the destination and moved into place only when complete, so a
    /// failed run never leaves a half-written database.
    @discardableResult
    public func build(inputDirectory: URL, output: URL, curation: Curation = Curation()) throws -> ConversionReport {
        let files = try CiqualFiles.locate(in: inputDirectory)
        var report = ConversionReport()
        report.edition = files.edition

        let constituentNames = try CiqualSource.readConstituents(files.constituents)
        report.constituentsInSource = constituentNames.count
        try Self.checkConstituents(constituentNames)

        let groups = try CiqualSource.readGroups(files.group)
        let foods = try CiqualSource.readFoods(files.alim)
        report.totalFoods = foods.count

        let wanted = Set(Constituents.kept.map(\.code)).union([Constituents.alcoholCode])
        let composition = try CiqualSource.readComposition(
            files.composition, wantedCodes: wanted, knownFoods: Set(foods.map(\.code))
        )
        if !composition.unparsable.isEmpty {
            throw BuildError.unparsableValues(
                count: composition.unparsable.count, entries: Array(composition.unparsable.prefix(20))
            )
        }
        if !composition.unknownFoods.isEmpty {
            throw BuildError.unknownFoodInComposition(
                count: composition.unknownFoods.count, firstCodes: Array(composition.unknownFoods.prefix(20))
            )
        }
        report.compositionRowsKept = composition.values.values.reduce(0) { $0 + $1.count }

        let groupTable = Self.groupTable(from: groups)
        report.groupCount = groupTable.count
        var prepared = Self.prepare(foods: foods, composition: composition.values, groupCodes: Set(groupTable.keys), report: &report)
        report.qualifierCounts = Self.qualifierCounts(foods: foods, composition: composition.values)
        prepared.removeAll { !$0.food.hasEnergy }
        report.exportedFoods = prepared.count
        try Self.check(curation, against: prepared)
        report.aliasCount = curation.aliases.count
        report.aliasedFoods = Set(curation.aliases.map(\.code)).count
        report.portionCount = curation.portions.count
        report.portionedFoods = Set(curation.portions.map(\.code)).count
        report.popularFoods = curation.popularity.count

        try Self.write(prepared: prepared, groupTable: groupTable, files: files, curation: curation, output: output)
        report.fileSizeBytes = (try? FileManager.default.attributesOfItem(atPath: output.path)[.size] as? Int) ?? 0
        return report
    }

    // MARK: - Source checks

    /// Every curated row must point at an exported food and repeat its exact Ciqual name.
    static func check(_ curation: Curation, against prepared: [PreparedFood]) throws {
        let names = Dictionary(prepared.map { ($0.food.sourceID, $0.food.name) }, uniquingKeysWith: { first, _ in first })
        func verify(_ file: String, _ line: Int, _ code: String, _ name: String) throws {
            guard let found = names[code] else { throw BuildError.curatedFoodUnknown(file: file, line: line, code: code) }
            guard found == name else {
                throw BuildError.curatedNameMismatch(file: file, line: line, code: code, expected: name, found: found)
            }
        }
        for item in curation.aliases { try verify(Curation.aliasesFile, item.line, item.code, item.name) }
        for item in curation.portions { try verify(Curation.portionsFile, item.line, item.code, item.name) }
        for item in curation.popularity { try verify(Curation.popularityFile, item.line, item.code, item.name) }
    }

    private static func checkConstituents(_ names: [String: String]) throws {
        for constituent in Constituents.kept {
            guard let name = names[constituent.code] else { throw BuildError.missingConstituent(code: constituent.code) }
            guard name.contains(constituent.unitMarker) else {
                throw BuildError.unexpectedConstituentUnit(code: constituent.code, expected: constituent.unitMarker, found: name)
            }
        }
        guard let alcohol = names[Constituents.alcoholCode] else {
            throw BuildError.missingConstituent(code: Constituents.alcoholCode)
        }
        guard alcohol.contains(Constituents.alcoholUnitMarker) else {
            throw BuildError.unexpectedConstituentUnit(
                code: Constituents.alcoholCode, expected: Constituents.alcoholUnitMarker, found: alcohol
            )
        }
    }

    // MARK: - Assembly

    struct PreparedFood {
        let food: ReferenceFood
        let groupCode: String?
    }

    /// Group code to (name, parent code). Top-level groups have no parent.
    static func groupTable(from rows: [CiqualGroupRow]) -> [String: (name: String, parent: String?)] {
        var table: [String: (name: String, parent: String?)] = [:]
        for row in rows {
            if CiqualSource.isRealCode(row.groupCode) { table[row.groupCode] = (row.groupName, nil) }
            if CiqualSource.isRealCode(row.subgroupCode) {
                table[row.subgroupCode] = (row.subgroupName, CiqualSource.isRealCode(row.groupCode) ? row.groupCode : nil)
            }
        }
        return table
    }

    private static func prepare(
        foods: [CiqualFoodRow], composition: [String: [String: NutrientValue]], groupCodes: Set<String>,
        report: inout ConversionReport
    ) -> [PreparedFood] {
        var result: [PreparedFood] = []
        for (index, row) in foods.enumerated() {
            let values = composition[row.code] ?? [:]
            var nutrients: [ReferenceNutrient: NutrientValue] = [:]
            for constituent in Constituents.kept {
                nutrients[constituent.nutrient] = values[constituent.code] ?? .missing
            }
            if nutrients[.energyKcal]?.amount == nil,
               let energy = ReferenceEnergy.calculatedKcal(
                   protein: nutrients[.protein] ?? .missing, carbs: nutrients[.carbs] ?? .missing,
                   fat: nutrients[.fat] ?? .missing, fiber: nutrients[.fiber] ?? .missing,
                   alcohol: values[Constituents.alcoholCode] ?? .missing
               ) {
                nutrients[.energyKcal] = energy
                report.calculatedEnergy.append(.init(code: row.code, name: row.name))
            }
            let groupCode = CiqualSource.isRealCode(row.subgroupCode) ? row.subgroupCode : row.groupCode
            let knownGroup = groupCodes.contains(groupCode)
            if !knownGroup { report.foodsWithUnknownGroup += 1 }
            let food = ReferenceFood(id: index + 1, sourceID: row.code, name: row.name, nutrients: nutrients)
            if !food.hasEnergy { report.excludedNoEnergy.append(.init(code: row.code, name: row.name)) }
            result.append(PreparedFood(food: food, groupCode: knownGroup ? groupCode : nil))
        }
        return result
    }

    private static func qualifierCounts(
        foods: [CiqualFoodRow], composition: [String: [String: NutrientValue]]
    ) -> [(name: String, counts: [NutrientQualifier: Int])] {
        let columns = Constituents.kept.map { ($0.nutrient.rawValue, $0.code) } + [("alcohol (build only)", Constituents.alcoholCode)]
        return columns.map { name, code in
            var counts: [NutrientQualifier: Int] = [:]
            for food in foods {
                let qualifier = composition[food.code]?[code]?.qualifier ?? .missing
                counts[qualifier, default: 0] += 1
            }
            return (name, counts)
        }
    }

    // MARK: - SQLite

    private static func write(
        prepared: [PreparedFood], groupTable: [String: (name: String, parent: String?)],
        files: CiqualFiles, curation: Curation, output: URL
    ) throws {
        let fileManager = FileManager.default
        let temporary = output.deletingLastPathComponent().appending(path: ".\(output.lastPathComponent).building")
        if fileManager.fileExists(atPath: temporary.path) {
            throw BuildError.staleTemporaryFile(path: temporary.path)
        }
        try fileManager.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
        do {
            let queue = try DatabaseQueue(path: temporary.path)
            try queue.write { db in
                try createSchema(db)
                try insertReference(db, prepared: prepared, groupTable: groupTable, files: files, curation: curation)
            }
            try queue.writeWithoutTransaction { db in
                try db.execute(sql: "PRAGMA journal_mode = DELETE")
                try db.execute(sql: "PRAGMA user_version = \(referenceSchemaVersion)")
                try db.execute(sql: "INSERT INTO food_fts(food_fts) VALUES('optimize')")
                try db.execute(sql: "VACUUM")
            }
            try queue.close()
            if fileManager.fileExists(atPath: output.path) {
                _ = try fileManager.replaceItemAt(output, withItemAt: temporary)
            } else {
                try fileManager.moveItem(at: temporary, to: output)
            }
        } catch {
            if fileManager.fileExists(atPath: temporary.path) {
                try? fileManager.trashItem(at: temporary, resultingItemURL: nil)
            }
            throw error
        }
    }

    static func createSchema(_ db: Database) throws {
        try db.execute(sql: """
            CREATE TABLE reference_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL) WITHOUT ROWID;
            CREATE TABLE food_group (
              code TEXT PRIMARY KEY, name_fr TEXT NOT NULL, parent TEXT REFERENCES food_group(code)
            ) WITHOUT ROWID;
            CREATE TABLE food (
              id INTEGER PRIMARY KEY,
              source TEXT NOT NULL DEFAULT 'ciqual',
              source_id TEXT NOT NULL,
              name_fr TEXT NOT NULL,
              name_norm TEXT NOT NULL,
              group_code TEXT REFERENCES food_group(code),
              popularity INTEGER NOT NULL DEFAULT 0,
              UNIQUE (source, source_id)
            );
            CREATE TABLE nutrient (key TEXT PRIMARY KEY, code TEXT NOT NULL, unit TEXT NOT NULL) WITHOUT ROWID;
            CREATE TABLE food_nutrient (
              food_id INTEGER NOT NULL REFERENCES food(id),
              nutrient TEXT NOT NULL REFERENCES nutrient(key),
              value REAL,
              qualifier TEXT NOT NULL CHECK (qualifier IN ('measured','trace','lessThan','missing','calculated')),
              PRIMARY KEY (food_id, nutrient)
            ) WITHOUT ROWID;
            CREATE TABLE food_alias (
              id INTEGER PRIMARY KEY,
              food_id INTEGER NOT NULL REFERENCES food(id),
              alias TEXT NOT NULL,
              alias_norm TEXT NOT NULL
            );
            CREATE INDEX food_alias_food ON food_alias(food_id);
            CREATE TABLE food_portion (
              id INTEGER PRIMARY KEY,
              food_id INTEGER NOT NULL REFERENCES food(id),
              label TEXT NOT NULL,
              grams REAL NOT NULL CHECK (grams > 0),
              is_default INTEGER NOT NULL DEFAULT 0
            );
            CREATE INDEX food_portion_food ON food_portion(food_id);
            CREATE TABLE food_search_doc (
              food_id INTEGER PRIMARY KEY REFERENCES food(id),
              name_norm TEXT NOT NULL,
              alias_norm TEXT NOT NULL
            );
            CREATE VIRTUAL TABLE food_fts USING fts5(
              name_norm, alias_norm,
              content='food_search_doc', content_rowid='food_id',
              tokenize='unicode61 remove_diacritics 2',
              prefix='2 3 4'
            );
            """)
    }

    private static func insertReference(
        _ db: Database, prepared: [PreparedFood], groupTable: [String: (name: String, parent: String?)],
        files: CiqualFiles, curation: Curation
    ) throws {
        let meta: [(String, String)] = [
            ("dataset_name", "Ciqual"),
            ("dataset_edition", files.year),
            ("dataset_date", files.isoDate),
            ("dataset_source", "https://ciqual.anses.fr/"),
            ("schema_version", String(referenceSchemaVersion)),
            ("food_count", String(prepared.count)),
        ]
        for (key, value) in meta {
            try db.execute(sql: "INSERT INTO reference_meta VALUES (?, ?)", arguments: [key, value])
        }
        // Parents first: a sub-group references its group.
        for (code, entry) in groupTable.sorted(by: { ($0.value.parent == nil ? 0 : 1, $0.key) < ($1.value.parent == nil ? 0 : 1, $1.key) }) {
            try db.execute(sql: "INSERT INTO food_group VALUES (?, ?, ?)", arguments: [code, entry.name, entry.parent])
        }
        for constituent in Constituents.kept {
            try db.execute(
                sql: "INSERT INTO nutrient VALUES (?, ?, ?)",
                arguments: [constituent.nutrient.rawValue, constituent.code, constituent.unit]
            )
        }
        let insertFood = try db.makeStatement(sql: "INSERT INTO food (id, source, source_id, name_fr, name_norm, group_code, popularity) VALUES (?, ?, ?, ?, ?, ?, ?)")
        let insertAlias = try db.makeStatement(sql: "INSERT INTO food_alias (food_id, alias, alias_norm) VALUES (?, ?, ?)")
        let insertPortion = try db.makeStatement(sql: "INSERT INTO food_portion (food_id, label, grams, is_default) VALUES (?, ?, ?, ?)")
        let popularity = Dictionary(uniqueKeysWithValues: curation.popularity.map { ($0.code, $0.value) })
        let aliases = Dictionary(grouping: curation.aliases, by: \.code)
        let portions = Dictionary(grouping: curation.portions, by: \.code)
        let insertNutrient = try db.makeStatement(sql: "INSERT INTO food_nutrient VALUES (?, ?, ?, ?)")
        let insertDoc = try db.makeStatement(sql: "INSERT INTO food_search_doc VALUES (?, ?, ?)")
        for item in prepared {
            let food = item.food
            let normalized = FoodTextNormalizer.normalize(food.name)
            try insertFood.execute(arguments: [food.id, food.source, food.sourceID, food.name, normalized, item.groupCode, popularity[food.sourceID] ?? 0])
            for nutrient in ReferenceNutrient.allCases {
                let value = food.value(nutrient)
                try insertNutrient.execute(arguments: [food.id, nutrient.rawValue, value.value, value.qualifier.rawValue])
            }
            var aliasNorms: [String] = []
            for alias in aliases[food.sourceID] ?? [] {
                let norm = FoodTextNormalizer.normalize(alias.alias)
                aliasNorms.append(norm)
                try insertAlias.execute(arguments: [food.id, alias.alias, norm])
            }
            for portion in portions[food.sourceID] ?? [] {
                try insertPortion.execute(arguments: [food.id, portion.label, portion.grams, portion.isDefault ? 1 : 0])
            }
            try insertDoc.execute(arguments: [food.id, normalized, aliasNorms.joined(separator: " ")])
        }
        try db.execute(sql: "INSERT INTO food_fts(food_fts) VALUES('rebuild')")
    }
}
