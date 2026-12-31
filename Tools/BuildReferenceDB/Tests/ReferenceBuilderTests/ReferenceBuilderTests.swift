import Foundation
import GRDB
import Testing
@testable import ReferenceBuilder

struct ReferenceBuilderTests {
    private func build(_ fixture: CiqualFixture = CiqualFixture()) throws -> (report: ConversionReport, queue: DatabaseQueue, output: URL) {
        let input = try fixture.write()
        let output = temporaryOutput()
        let report = try ReferenceBuilder().build(inputDirectory: input, output: output)
        var configuration = Configuration()
        configuration.readonly = true
        return (report, try DatabaseQueue(path: output.path, configuration: configuration), output)
    }

    @Test func `Foods without a computable energy are left out, the others kept`() throws {
        let (report, queue, _) = try build()
        let codes = try queue.read { try String.fetchAll($0, sql: "SELECT source_id FROM food ORDER BY id") }
        #expect(codes == ["1000", "1001", "1002", "24999"])
        #expect(report.totalFoods == 6)
        #expect(report.exportedFoods == 4)
        #expect(report.excludedNoEnergy.map(\.code) == ["1003", "1004"])
    }

    @Test func `Values keep their qualifier and a measured zero is not a missing value`() throws {
        let (_, queue, _) = try build()
        try queue.read { db in
            let cream = try nutrientRow(db, source: "1000", nutrient: "energy_kcal")
            #expect(cream?.value == 290)
            #expect(cream?.qualifier == "measured")
            let fiber = try nutrientRow(db, source: "1000", nutrient: "fiber")
            #expect(fiber?.value == nil)
            #expect(fiber?.qualifier == "trace")
            let sugars = try nutrientRow(db, source: "1000", nutrient: "sugars")
            #expect(sugars?.value == 0.5)
            #expect(sugars?.qualifier == "lessThan")
            let satFat = try nutrientRow(db, source: "1000", nutrient: "saturated_fat")
            #expect(satFat?.value == nil)
            #expect(satFat?.qualifier == "missing")
            let water = try nutrientRow(db, source: "1001", nutrient: "energy_kcal")
            #expect(water?.value == 0)
            #expect(water?.qualifier == "measured")
        }
    }

    @Test func `A missing energy is calculated from the macros and flagged`() throws {
        let (report, queue, _) = try build()
        try queue.read { db in
            let feta = try nutrientRow(db, source: "1002", nutrient: "energy_kcal")
            #expect(feta?.value == 264.7)
            #expect(feta?.qualifier == "calculated")
        }
        #expect(report.calculatedEnergy.map(\.code) == ["1002"])
    }

    @Test func `Names are indexed normalized and found by an accent-free prefix query`() throws {
        let (_, queue, _) = try build()
        try queue.read { db in
            let names = try String.fetchAll(
                db,
                sql: "SELECT f.name_fr FROM food_fts JOIN food f ON f.id = food_fts.rowid WHERE food_fts MATCH ?",
                arguments: ["\"creme\" AND \"fraich\"*"]
            )
            #expect(names == ["Crème fraîche épaisse"])
            let value1 = try String.fetchOne(db, sql: "SELECT name_norm FROM food WHERE source_id = '1000'")
            #expect(value1 == "creme fraiche epaisse")
        }
    }

    @Test func `Groups form a two-level tree and a food without group is kept`() throws {
        let (report, queue, _) = try build()
        try queue.read { db in
            let value2 = try String.fetchOne(db, sql: "SELECT parent FROM food_group WHERE code = '0101'")
            #expect(value2 == "01")
            let value3 = try String.fetchOne(db, sql: "SELECT parent FROM food_group WHERE code = '01'")
            #expect(value3 == nil)
            let value4 = try String.fetchOne(db, sql: "SELECT group_code FROM food WHERE source_id = '1000'")
            #expect(value4 == "0101")
            let value5 = try String.fetchOne(db, sql: "SELECT group_code FROM food WHERE source_id = '1001'")
            #expect(value5 == "0102")
            let value6 = try String.fetchOne(db, sql: "SELECT group_code FROM food WHERE source_id = '24999'")
            #expect(value6 == nil)
        }
        #expect(report.foodsWithUnknownGroup == 1)
    }

    @Test func `Metadata records the edition and the schema version`() throws {
        let (_, queue, output) = try build()
        try queue.read { db in
            let meta = try Row.fetchAll(db, sql: "SELECT key, value FROM reference_meta").reduce(into: [String: String]()) { $0[$1["key"]] = $1["value"] }
            #expect(meta["dataset_edition"] == "2025")
            #expect(meta["dataset_date"] == "2025-11-03")
            #expect(meta["schema_version"] == "1")
            #expect(meta["food_count"] == "4")
            let value7 = try Int.fetchOne(db, sql: "PRAGMA user_version")
            #expect(value7 == referenceSchemaVersion)
            let value8 = try String.fetchOne(db, sql: "PRAGMA journal_mode")
            #expect(value8 == "delete")
        }
        #expect(!FileManager.default.fileExists(atPath: output.deletingLastPathComponent().appending(path: ".ciqual.sqlite.building").path))
    }

    @Test func `Only the kept constituents are stored`() throws {
        let (_, queue, _) = try build()
        try queue.read { db in
            let stored = try String.fetchAll(db, sql: "SELECT DISTINCT nutrient FROM food_nutrient ORDER BY nutrient")
            #expect(stored.count == 10)
            #expect(!stored.contains("alcohol"))
            let value9 = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM food_nutrient")
            #expect(value9 == 4 * 10)
        }
    }

    @Test func `The report counts qualifiers per constituent over every source food`() throws {
        let (report, _, _) = try build()
        let kcal = report.qualifierCounts.first { $0.name == "energy_kcal" }?.counts
        #expect(kcal?[.measured] == 3)
        #expect(kcal?[.missing] == 3)
        #expect(report.rendered().contains("Foods exported: 4"))
    }

    @Test func `Running again replaces the database`() throws {
        let input = try CiqualFixture().write()
        let output = temporaryOutput()
        try ReferenceBuilder().build(inputDirectory: input, output: output)
        let second = try ReferenceBuilder().build(inputDirectory: input, output: output)
        #expect(second.exportedFoods == 4)
    }

    @Test func `An unknown value format stops the build and names the value`() throws {
        var fixture = CiqualFixture()
        fixture.foods[0].values["31000"] = "[5-10]"
        let input = try fixture.write()
        let output = temporaryOutput()
        #expect(throws: BuildError.unparsableValues(count: 1, entries: ["1000/31000: [5-10]"])) {
            try ReferenceBuilder().build(inputDirectory: input, output: output)
        }
        #expect(!FileManager.default.fileExists(atPath: output.path))
    }

    @Test func `A renumbered constituent stops the build`() throws {
        var fixture = CiqualFixture()
        fixture.dropConstituents = ["328"]
        #expect(throws: BuildError.missingConstituent(code: "328")) {
            try ReferenceBuilder().build(inputDirectory: try fixture.write(), output: temporaryOutput())
        }
    }

    @Test func `A constituent in another unit stops the build`() throws {
        var fixture = CiqualFixture()
        fixture.constituentOverrides["400"] = "Eau (mg/100 g)"
        #expect(throws: BuildError.unexpectedConstituentUnit(code: "400", expected: "(g/100 g)", found: "Eau (mg/100 g)")) {
            try ReferenceBuilder().build(inputDirectory: try fixture.write(), output: temporaryOutput())
        }
    }

    @Test func `A missing file stops the build`() throws {
        let empty = FileManager.default.temporaryDirectory.appending(path: "empty-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        #expect(throws: BuildError.self) {
            try ReferenceBuilder().build(inputDirectory: empty, output: temporaryOutput())
        }
    }

    @Test func `Files from two editions stop the build`() throws {
        let directory = try CiqualFixture().write()
        try FileManager.default.moveItem(
            at: directory.appending(path: "compo_2025_11_03.xml"), to: directory.appending(path: "compo_2024_01_01.xml")
        )
        #expect(throws: BuildError.inconsistentEditions(["2024_01_01", "2025_11_03"])) {
            try ReferenceBuilder().build(inputDirectory: directory, output: temporaryOutput())
        }
    }

    @Test func `A composition row for an unknown food stops the build`() throws {
        let directory = try CiqualFixture().write()
        let compo = directory.appending(path: "compo_2025_11_03.xml")
        var text = try String(contentsOf: compo, encoding: .utf8)
        text = text.replacingOccurrences(of: "</TABLE>", with: "<COMPO><alim_code> 9999 </alim_code><const_code> 328 </const_code><teneur> 1 </teneur></COMPO></TABLE>")
        try text.write(to: compo, atomically: true, encoding: .utf8)
        #expect(throws: BuildError.unknownFoodInComposition(count: 1, firstCodes: ["9999"])) {
            try ReferenceBuilder().build(inputDirectory: directory, output: temporaryOutput())
        }
    }

    @Test func `A malformed XML file stops the build`() throws {
        let directory = try CiqualFixture().write()
        try "<TABLE><ALIM><alim_code>1</ALIM>".write(
            to: directory.appending(path: "alim_2025_11_03.xml"), atomically: true, encoding: .utf8
        )
        #expect(throws: BuildError.self) {
            try ReferenceBuilder().build(inputDirectory: directory, output: temporaryOutput())
        }
    }
}
