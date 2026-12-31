import Domain
import Foundation
import GRDB
import Testing
@testable import Reference

/// Acceptance criteria of docs/nutrition-data-analysis.md, section 15. Each expected name is an
/// editorial choice: the food a French user most likely means by the everyday word.
private let everydayFoods: [(query: String, expected: String)] = [
    ("pomme", "Pomme, chair sans peau, crue (aliment moyen)"),
    ("banane", "Banane, chair sans peau, crue"),
    ("orange", "Orange, chair sans peau, sans pépins, crue"),
    ("poire", "Poire, chair et peau, crue"),
    ("fraise", "Fraise, crue"),
    ("raisin", "Raisin noir, cru"),
    ("tomate", "Tomate ronde, crue"),
    ("carotte", "Carotte, crue"),
    ("pomme de terre", "Pomme de terre, cuite (aliment moyen)"),
    ("courgette", "Courgette, chair et peau, crue"),
    ("salade", "Laitue, crue"),
    ("oignon", "Oignon, cru"),
    ("riz", "Riz blanc, cuit, sans sel ajouté"),
    ("pâtes", "Pâtes sèches, standard, cuites, sans sel ajouté"),
    ("pain", "Pain blanc (par ex. : baguette, boule…)"),
    ("lait", "Lait demi-écrémé, UHT"),
    ("beurre", "Beurre à 80% MG minimum, doux"),
    ("oeuf", "Oeuf cru"),
    ("fromage", "Fromage (aliment moyen)"),
    ("yaourt", "Yaourt ou lait fermenté, nature"),
    ("poulet", "Poulet, filet sans peau grillé/poêlé"),
    ("jambon", "Jambon cuit, choix"),
    ("steak haché", "Boeuf, steak haché 15% MG cuit"),
    ("saumon", "Saumon, élevage, cru"),
    ("thon", "Thon, au naturel, appertisé, égoutté"),
    ("lentilles", "Lentille, bouillie/cuite à l'eau (aliment moyen)"),
    ("haricots verts", "Haricot vert, cuit"),
    ("huile d'olive", "Huile d'olive vierge extra"),
    ("sucre", "Sucre blanc"),
    ("farine", "Farine de blé tendre ou froment T65"),
    ("chocolat", "Chocolat noir 50 % de cacao environ, tablette"),
    ("café", "Café, instantané, sans sucres ajoutés, prêt à boire"),
    ("thé", "Thé infusé, sans sucres ajoutés"),
    ("eau", "Eau minérale (aliment moyen)"),
    ("vin", "Vin rouge"),
    ("jus d'orange", "Jus d'orange, pur jus"),
    ("miel", "Miel"),
    ("confiture", "Confiture ou marmelade ou gelée, tout type de fruits, non allégée en sucres (aliment moyen)"),
    ("biscuit", "Biscuit sec nature"),
    ("pizza", "Pizza (aliment moyen)"),
    ("frites", "Frites de pommes de terre, surgelées, cuites en friteuse"),
    ("avocat", "Avocat, chair sans peau, sans noyau, cru"),
    ("concombre", "Concombre, chair et peau, cru"),
    ("champignon", "Champignon, tout type, cru"),
    ("brocoli", "Brocoli, cuit à la vapeur"),
    ("épinards", "Épinard, cuit"),
    ("crème fraîche", "Crème 30% MG, épaisse, rayon frais"),
    ("fromage blanc", "Fromage blanc, nature, 2-3% MG"),
    ("lardons", "Lardon fumé, cuit"),
    ("mozzarella", "Mozzarella au lait de vache"),
]

/// Gaps found by running 200 real entries (step 8): the food exists in Ciqual under another name.
private let measuredGaps: [(query: String, expected: String)] = [
    ("crêpe", "Crêpe, nature, préemballée, rayon frais"),
    ("omelette", "Omelette nature, faite maison"),
    ("cerises", "Ceriser, chair et peau, sans noyau, crue"),
    ("chicon", "Endive, crue"),
    ("maïs en boîte", "Maïs doux, appertisé, égoutté"),
    ("kebab", "Sandwich grec ou kebab, pita, crudités"),
    ("sushi saumon", "Sushi ou maki aux produits de la mer"),
    ("glace vanille", "Glace ou crème glacée, en bac"),
    ("Coca zéro", "Cola, sans sucres ajoutés, avec édulcorants"),
    ("bière blonde", "Bière \"coeur de marché\" (4-5° alcool)"),
]

private let packageRoot = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

struct AcceptanceTests {
    private let store = FoodReferenceStore.bundled()

    @Test func `The list holds fifty everyday foods`() {
        #expect(everydayFoods.count == 50)
        #expect(Set(everydayFoods.map(\.query)).count == 50)
    }

    @Test(arguments: everydayFoods)
    func `An everyday word gives its everyday food first`(item: (query: String, expected: String)) async throws {
        let first = try await store.search(item.query, limit: 1).first
        #expect(first?.name == item.expected)
    }

    @Test(arguments: measuredGaps)
    func `A gap found on real entries stays fixed`(item: (query: String, expected: String)) async throws {
        let first = try await store.search(item.query, limit: 1).first
        #expect(first?.name == item.expected)
    }

    @Test func `Every search stays under 50 ms with the full database open`() async throws {
        _ = try await store.search("riz", limit: 10) // opens the database
        let clock = ContinuousClock()
        var slowest = (query: "", time: Duration.zero)
        for item in everydayFoods {
            let time = try await clock.measure { _ = try await store.search(item.query, limit: 10) }
            if time > slowest.time { slowest = (item.query, time) }
        }
        #expect(slowest.time < .milliseconds(50), "\(slowest.query) took \(slowest.time)")
    }

    @Test func `The reference package has no network code or dependency`() throws {
        let sources = packageRoot.appending(path: "Sources/Reference")
        let files = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        let forbidden = ["URLSession", "URLRequest", "import Network", "CFNetwork", "NWConnection", "WebKit"]
        var scanned = 0
        for case let file as URL in files where file.pathExtension == "swift" {
            scanned += 1
            let text = try String(contentsOf: file, encoding: .utf8)
            for word in forbidden {
                #expect(!text.contains(word), "\(file.lastPathComponent) uses \(word)")
            }
        }
        #expect(scanned > 0)
        let manifest = try String(contentsOf: packageRoot.appending(path: "Package.swift"), encoding: .utf8)
        #expect(manifest.components(separatedBy: ".package(").count - 1 == 2, "Only Domain and GRDB are allowed")
    }

    @Test func `A copied food is unchanged when the database is replaced by a later edition`() async throws {
        let original = try #require(try await store.search("riz", limit: 1).first)
        let copy = original.makeFood()

        // A "later edition": the same file with a different energy value for that food.
        let source = packageRoot.appending(path: "Sources/Reference/Resources/ciqual.sqlite")
        let replacement = FileManager.default.temporaryDirectory.appending(path: "edition-\(UUID().uuidString).sqlite")
        try FileManager.default.copyItem(at: source, to: replacement)
        defer { try? FileManager.default.removeItem(at: replacement) }
        let queue = try DatabaseQueue(path: replacement.path)
        try await queue.write { db in
            try db.execute(sql: "UPDATE food_nutrient SET value = value + 100 WHERE food_id = ? AND nutrient = 'energy_kcal'", arguments: [original.id])
        }
        let later = FoodReferenceStore(databaseURL: replacement)
        let changed = try #require(try await later.search("riz", limit: 1).first)

        #expect(changed.value(.energyKcal).amount != original.value(.energyKcal).amount)
        #expect(copy.nutrition.calories == original.value(.energyKcal).amount)
        #expect(copy.source == original.librarySource)
    }
}
