import Foundation
import GRDB
import Testing
@testable import ReferenceBuilder

struct CurationTests {
    private let header = [
        "aliases.csv": "code;name;alias",
        "portions.csv": "code;name;label;grams;default",
        "popularity.csv": "code;name;popularity",
    ]

    /// A curation folder with the three files; `rows` maps a file name to its data lines.
    private func folder(_ rows: [String: [String]] = [:]) throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appending(path: "curation-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (file, head) in header {
            let body = (["# comment", head, ""] + (rows[file] ?? [])).joined(separator: "\n")
            try body.write(to: directory.appending(path: file), atomically: true, encoding: .utf8)
        }
        return directory
    }

    private func build(_ rows: [String: [String]]) throws -> (report: ConversionReport, queue: DatabaseQueue) {
        let curation = try Curation.load(from: try folder(rows))
        let input = try CiqualFixture().write()
        let output = temporaryOutput()
        let report = try ReferenceBuilder().build(inputDirectory: input, output: output, curation: curation)
        var configuration = Configuration()
        configuration.readonly = true
        return (report, try DatabaseQueue(path: output.path, configuration: configuration))
    }

    @Test func `Aliases make a food findable by a word its label does not contain`() throws {
        let (report, queue) = try build([
            "aliases.csv": ["1000;Crème fraîche épaisse;crème épaisse du frigo", "1000;Crème fraîche épaisse;CREME"],
        ])
        #expect(report.aliasCount == 2 && report.aliasedFoods == 1)
        try queue.read { db in
            let found = try String.fetchAll(
                db, sql: "SELECT f.source_id FROM food_fts JOIN food f ON f.id = food_fts.rowid WHERE food_fts MATCH ?",
                arguments: ["\"frigo\""]
            )
            #expect(found == ["1000"])
            let raw = try String.fetchAll(db, sql: "SELECT alias FROM food_alias ORDER BY id")
            #expect(raw == ["crème épaisse du frigo", "CREME"])
            let norm = try String.fetchOne(db, sql: "SELECT alias_norm FROM food_search_doc WHERE food_id = (SELECT id FROM food WHERE source_id = '1000')")
            #expect(norm == "creme epaisse frigo creme")
        }
    }

    @Test func `Portions keep their order and the default one comes first`() throws {
        let (report, queue) = try build([
            "portions.csv": ["1000;Crème fraîche épaisse;1 c. à café;5;0", "1000;Crème fraîche épaisse;1 c. à soupe;15;1"],
        ])
        #expect(report.portionCount == 2 && report.portionedFoods == 1)
        try queue.read { db in
            let rows = try Row.fetchAll(db, sql: "SELECT label, grams, is_default FROM food_portion ORDER BY is_default DESC, id")
            #expect(rows.map { $0["label"] as String } == ["1 c. à soupe", "1 c. à café"])
            #expect(rows.map { $0["grams"] as Double } == [15, 5])
        }
    }

    @Test func `Popularity is stored and defaults to zero`() throws {
        let (report, queue) = try build(["popularity.csv": ["1000;Crème fraîche épaisse;80"]])
        #expect(report.popularFoods == 1)
        try queue.read { db in
            let curated = try Int.fetchOne(db, sql: "SELECT popularity FROM food WHERE source_id = '1000'")
            let other = try Int.fetchOne(db, sql: "SELECT popularity FROM food WHERE source_id = '1001'")
            #expect(curated == 80)
            #expect(other == 0)
        }
    }

    @Test func `A code that is not an exported food stops the build`() throws {
        // 1003 exists in the source but is excluded for lack of energy.
        #expect(throws: BuildError.curatedFoodUnknown(file: "aliases.csv", line: 4, code: "1003")) {
            try build(["aliases.csv": ["1003;Pastis, prêt à boire;pastis"]])
        }
        #expect(throws: BuildError.curatedFoodUnknown(file: "popularity.csv", line: 4, code: "9999")) {
            try build(["popularity.csv": ["9999;Nulle part;10"]])
        }
    }

    @Test func `A name that differs from Ciqual stops the build`() {
        #expect(throws: BuildError.curatedNameMismatch(
            file: "portions.csv", line: 4, code: "1000", expected: "Crème fraîche", found: "Crème fraîche épaisse"
        )) {
            try build(["portions.csv": ["1000;Crème fraîche;1 pot;100;1"]])
        }
    }

    @Test(arguments: [
        ("aliases.csv", "1000;Crème fraîche épaisse;!!!"),
        ("aliases.csv", "1000;Crème fraîche épaisse"),
        ("aliases.csv", "1000;Crème fraîche épaisse; "),
        ("portions.csv", "1000;Crème fraîche épaisse;1 pot;0;1"),
        ("portions.csv", "1000;Crème fraîche épaisse;1 pot;abc;1"),
        ("portions.csv", "1000;Crème fraîche épaisse;1 pot;50;2"),
        ("popularity.csv", "1000;Crème fraîche épaisse;101"),
        ("popularity.csv", "1000;Crème fraîche épaisse;-1"),
        ("popularity.csv", "1000;Crème fraîche épaisse;9,5"),
    ])
    func `A malformed row is refused with its file and line`(file: String, row: String) throws {
        let directory = try folder([file: [row]])
        do {
            _ = try Curation.load(from: directory)
            Issue.record("\(file) row \"\(row)\" was accepted")
        } catch let BuildError.curation(failedFile, line, _) {
            #expect(failedFile == file)
            #expect(line == 4)
        }
    }

    @Test func `Duplicates are refused`() throws {
        for (file, rows) in [
            ("aliases.csv", ["1000;N;riz", "1000;N;RIZ"]),
            ("portions.csv", ["1000;N;1 pot;50;1", "1000;N;1 Pot;60;0"]),
            ("portions.csv", ["1000;N;1 pot;50;1", "1000;N;2 pots;100;1"]),
            ("popularity.csv", ["1000;N;10", "1000;N;20"]),
        ] {
            let directory = try folder([file: rows])
            #expect(throws: BuildError.self, "\(file) \(rows)") { try Curation.load(from: directory) }
        }
    }

    @Test func `A missing file or a wrong header is refused`() throws {
        let directory = try folder()
        try "code;alias".write(to: directory.appending(path: "aliases.csv"), atomically: true, encoding: .utf8)
        #expect(throws: BuildError.self) { try Curation.load(from: directory) }
        let missing = FileManager.default.temporaryDirectory.appending(path: "nope-\(UUID().uuidString)")
        #expect(throws: BuildError.self) { try Curation.load(from: missing) }
    }
}
