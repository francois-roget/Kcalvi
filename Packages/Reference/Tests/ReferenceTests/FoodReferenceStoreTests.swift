import Domain
import Foundation
import GRDB
import Testing
@testable import Reference

/// The error a typed-throws call ends with, or nil when it succeeds.
private func failure<T>(_ body: () async throws(DomainError) -> T) async -> DomainError? {
    do {
        _ = try await body()
        return nil
    } catch {
        return error
    }
}

struct BundledDatabaseTests {
    private let store = FoodReferenceStore.bundled()

    @Test func `The shipped database declares its edition`() async throws {
        let edition = try await store.edition()
        #expect(edition.name == "Ciqual")
        #expect(edition.edition == "2025")
        #expect(edition.date == "2025-11-03")
        #expect(edition.sourceURL == "https://ciqual.anses.fr/")
        #expect(edition.foodCount > 3000)
    }

    @Test func `riz finds a rice before its derivatives`() async throws {
        let results = try await store.search("riz", limit: 5)
        let first = try #require(results.first)
        #expect(first.name.hasPrefix("Riz"))
    }

    @Test(arguments: [("oeuf", "œufs"), ("creme epaisse", "Crème épaisse"), ("POULET", "poulet")])
    func `Case, accents and plurals do not change the result`(a: String, b: String) async throws {
        let first = try await store.search(a, limit: 10).map(\.id)
        let second = try await store.search(b, limit: 10).map(\.id)
        #expect(!first.isEmpty)
        #expect(first == second)
    }

    @Test func `A word still being typed finds the food`() async throws {
        let results = try await store.search("poul", limit: 10)
        #expect(results.contains { $0.name.hasPrefix("Poulet") })
    }

    @Test func `Word order does not matter`() async throws {
        let results = try await store.search("poulet blanc", limit: 10)
        #expect(results.contains { $0.name.lowercased().contains("blanc") && $0.name.hasPrefix("Poulet") })
    }

    @Test(arguments: [
    ("pomme", "Pomme, chair sans peau, crue (aliment moyen)"),
    ("beurre", "Beurre à 80% MG minimum, doux"),
    ("pates", "Pâtes sèches, standard, cuites, sans sel ajouté"),
    ("pâtes", "Pâtes sèches, standard, cuites, sans sel ajouté"),
    ("spaghetti", "Pâtes sèches, standard, cuites, sans sel ajouté"),
    ("farine", "Farine de blé tendre ou froment T65"),
    ("crème fraîche", "Crème 30% MG, épaisse, rayon frais"),
    ("creme fraiche", "Crème 30% MG, épaisse, rayon frais"),
    ("riz", "Riz blanc, cuit, sans sel ajouté"),
    ("blanc de poulet", "Poulet, filet sans peau grillé/poêlé"),
    ("lait", "Lait demi-écrémé, UHT"),
    ("oeufs", "Oeuf cru"),
    ("pomme de terre", "Pomme de terre, cuite (aliment moyen)"),
    ("coca", "Cola, sucré"),
    ("jambon", "Jambon cuit, choix"),
    ("pain", "Pain blanc (par ex. : baguette, boule…)"),
])
func `Common words give the everyday food first`(query: String, expected: String) async throws {
    let results = try await store.search(query, limit: 3)
    #expect(results.first?.name == expected)
}

@Test func `A typed pâté with its accent finds pâté, not pasta`() async throws {
    let results = try await store.search("pâté", limit: 3)
    #expect(results.first?.name.hasPrefix("Pâté") == true)
}

@Test func `Typing the start of lait does not favour laitue`() async throws {
    let results = try await store.search("lait", limit: 2)
    #expect(results.map(\.name).contains("Laitue, crue") == false)
}

@Test func `Curated portions come with the food, the default one first`() async throws {
    let egg = try #require(try await store.search("oeuf", limit: 1).first)
    #expect(egg.portions.first?.label == "1 oeuf")
    #expect(egg.portions.first?.grams == 55)
    let oil = try #require(try await store.search("huile d'olive", limit: 1).first)
    #expect(oil.portions.map(\.grams) == [10, 4])
}

@Test func `A curated portion reaches the library copy`() async throws {
    let egg = try #require(try await store.search("oeuf", limit: 1).first)
    let copy = egg.makeFood()
    #expect(copy.portions.first?.label == "1 oeuf")
    #expect(copy.portions.first?.quantity == 55)
}

@Test func `The limit is respected`() async throws {
        let three = try await store.search("fromage", limit: 3)
        let none = try await store.search("fromage", limit: 0)
        #expect(three.count == 3)
        #expect(none.isEmpty)
    }

    @Test(arguments: ["", "  ", "de la", "\"", "*", "NEAR(", "poulet\" OR \"", "riz*", "-riz", "col:riz", "a AND b", "'; DROP TABLE food; --"])
    func `Odd input never fails`(query: String) async throws {
        _ = try await store.search(query, limit: 10)
    }

    @Test func `Unknown words find nothing`() async throws {
        let results = try await store.search("zzzzqqqq", limit: 10)
        #expect(results.isEmpty)
    }

    @Test func `Results carry their nutrients with qualifiers`() async throws {
        let rice = try #require(try await store.search("riz blanc cuit", limit: 1).first)
        #expect(rice.value(.energyKcal).qualifier == .measured)
        #expect((rice.value(.energyKcal).amount ?? 0) > 100)
        #expect(rice.groupName != nil)
        #expect(rice.source == "ciqual")
        #expect(Set(rice.nutrients.keys) == Set(ReferenceNutrient.allCases))
    }

    @Test func `A measured zero energy is kept, water is searchable`() async throws {
        let water = try #require(try await store.search("eau du robinet", limit: 1).first)
        #expect(water.value(.energyKcal).qualifier == .measured)
        #expect(water.value(.energyKcal).amount == 0)
        #expect(water.hasEnergy)
    }

    @Test func `A feta without source energy has a calculated one`() async throws {
        let results = try await store.search("fromage feta brebis 100", limit: 10)
        let feta = try #require(results.first { $0.sourceID == "12061" })
        #expect(feta.hasCalculatedEnergy)
        // 4 x 16.3 + 4 x 0.83 + 9 x 21.8 (+ fibre, alcohol) from the source macros.
        let kcal = try #require(feta.value(.energyKcal).amount)
        #expect(kcal > 200 && kcal < 300)
    }

    @Test(arguments: ["riz", "poulet", "lait", "pomme", "fromage", "pain", "vin", "huile", "sucre", "eau", "jus", "soupe"])
    func `Every searchable food has an energy value`(query: String) async throws {
        let results = try await store.search(query, limit: 100)
        #expect(!results.isEmpty)
        #expect(results.allSatisfy { $0.hasEnergy })
    }

    @Test func `A food found by search is the one find returns`() async throws {
        let hit = try #require(try await store.search("camembert", limit: 1).first)
        let found = try await store.find(id: hit.id)
        #expect(found == hit)
    }

    @Test func `An unknown id is not found`() async {
        let error = await failure { () async throws(DomainError) -> ReferenceFood in try await store.find(id: -1) }
        #expect(error == .notFound(entity: "ReferenceFood"))
    }

    @Test func `A chosen food is copied into a library food`() async throws {
        let reference = try #require(try await store.search("camembert", limit: 1).first)
        let food = reference.makeFood()
        #expect(food.name == reference.name)
        #expect(food.source == "ciqual:\(reference.sourceID)")
        #expect(food.referenceQuantity == 100 && food.referenceUnit == "g")
        #expect(food.nutrition.calories == reference.value(.energyKcal).amount)
    }

    @Test func `Searches can run at the same time`() async throws {
        let expected = try await store.search("poulet", limit: 20).map(\.id)
        let outcomes = try await withThrowingTaskGroup(of: [Int].self) { group in
            for _ in 0..<20 { group.addTask { try await store.search("poulet", limit: 20).map(\.id) } }
            return try await group.reduce(into: []) { $0.append($1) }
        }
        #expect(outcomes.count == 20)
        #expect(outcomes.allSatisfy { $0 == expected })
    }

    @Test func `A search is fast once the database is open`() async throws {
        _ = try await store.search("riz", limit: 30)
        let queries = ["riz", "poulet", "pomme de terre", "yaourt nature", "huile d'olive", "pain complet", "steak haché", "chocolat noir", "poul", "lait"]
        let clock = ContinuousClock()
        let elapsed = try await clock.measure {
            for query in queries { _ = try await store.search(query, limit: 30) }
        }
        let perSearch = elapsed / queries.count
        #expect(perSearch < .milliseconds(50), "average \(perSearch) per search")
    }
}

struct DatabaseProblemTests {
    private func temporaryFile() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "reference-\(UUID().uuidString).sqlite")
    }

    @Test func `A missing file is reported as unavailable`() async {
        let store = FoodReferenceStore(databaseURL: temporaryFile())
        let error = await failure { () async throws(DomainError) -> [ReferenceFood] in try await store.search("riz", limit: 5) }
        #expect(error?.code == "REFERENCE_UNAVAILABLE")
    }

    @Test func `A file that is not a database is reported`() async throws {
        let url = temporaryFile()
        try Data("not a database".utf8).write(to: url)
        let store = FoodReferenceStore(databaseURL: url)
        let error = await failure { () async throws(DomainError) -> [ReferenceFood] in try await store.search("riz", limit: 5) }
        #expect(error?.code == "REFERENCE_UNAVAILABLE" || error?.code == "REFERENCE_CORRUPT")
    }

    @Test(arguments: [0, 2, 99])
    func `A schema version this code does not know is refused`(version: Int) async throws {
        let url = temporaryFile()
        let queue = try DatabaseQueue(path: url.path)
        try await queue.write { try $0.execute(sql: "PRAGMA user_version = \(version)") }
        try queue.close()
        let store = FoodReferenceStore(databaseURL: url)
        let error = await failure { () async throws(DomainError) -> ReferenceEdition in try await store.edition() }
        #expect(error?.code == "REFERENCE_CORRUPT")
    }

    @Test func `A stored value that makes no sense is refused, not read`() async throws {
        let url = temporaryFile()
        let queue = try DatabaseQueue(path: url.path)
        try await queue.write { db in
            try db.execute(sql: """
                CREATE TABLE food_group (code TEXT PRIMARY KEY, name_fr TEXT NOT NULL, parent TEXT);
                CREATE TABLE food (id INTEGER PRIMARY KEY, source TEXT NOT NULL, source_id TEXT NOT NULL, name_fr TEXT NOT NULL, name_norm TEXT NOT NULL, group_code TEXT, popularity INTEGER NOT NULL DEFAULT 0);
                CREATE TABLE food_nutrient (food_id INTEGER NOT NULL, nutrient TEXT NOT NULL, value REAL, qualifier TEXT NOT NULL);
                CREATE TABLE food_portion (id INTEGER PRIMARY KEY, food_id INTEGER NOT NULL, label TEXT NOT NULL, grams REAL NOT NULL, is_default INTEGER NOT NULL DEFAULT 0);
                INSERT INTO food (id, source, source_id, name_fr, name_norm) VALUES (1, 'ciqual', '1', 'Riz', 'riz');
                INSERT INTO food_nutrient VALUES (1, 'energy_kcal', NULL, 'measured');
                PRAGMA user_version = 1;
                """)
        }
        try queue.close()
        let store = FoodReferenceStore(databaseURL: url)
        let error = await failure { () async throws(DomainError) -> ReferenceFood in try await store.find(id: 1) }
        #expect(error?.code == "REFERENCE_CORRUPT")
    }

    @Test func `The error codes and messages are stable`() {
        #expect(DomainError.referenceUnavailable(reason: "x").code == "REFERENCE_UNAVAILABLE")
        #expect(DomainError.referenceCorrupt(reason: "x").code == "REFERENCE_CORRUPT")
        #expect(DomainError.referenceCorrupt(reason: "x").message.contains("x"))
    }
}
