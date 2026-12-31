import Domain
import Foundation

/// The four Ciqual files the build needs, found by name in one folder.
struct CiqualFiles {
    let edition: String  // "2025_11_03"
    let alim: URL
    let group: URL
    let constituents: URL
    let composition: URL

    /// "2025" for edition "2025_11_03".
    var year: String { String(edition.prefix(4)) }
    /// "2025-11-03".
    var isoDate: String { edition.replacingOccurrences(of: "_", with: "-") }

    static func locate(in directory: URL) throws -> CiqualFiles {
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        func find(_ prefix: String) throws -> (url: URL, edition: String) {
            let pattern = "^\(prefix)_(\\d{4}_\\d{2}_\\d{2})\\.xml$"
            let matches = names.filter { $0.range(of: pattern, options: .regularExpression) != nil }
            guard !matches.isEmpty else {
                throw BuildError.missingInputFile(pattern: "\(prefix)_YYYY_MM_DD.xml", directory: directory.path)
            }
            guard matches.count == 1, let name = matches.first else {
                throw BuildError.ambiguousInputFile(pattern: "\(prefix)_*.xml", matches: matches.sorted())
            }
            let edition = String(name.dropFirst(prefix.count + 1).dropLast(4))
            return (directory.appending(path: name), edition)
        }
        let alim = try find("alim")
        let group = try find("alim_grp")
        let constituents = try find("const")
        let composition = try find("compo")
        let editions = Set([alim.edition, group.edition, constituents.edition, composition.edition])
        guard editions.count == 1, let edition = editions.first else {
            throw BuildError.inconsistentEditions(editions.sorted())
        }
        return CiqualFiles(
            edition: edition, alim: alim.url, group: group.url,
            constituents: constituents.url, composition: composition.url
        )
    }
}

struct CiqualFoodRow {
    let code: String
    let name: String
    let groupCode: String
    let subgroupCode: String
}

struct CiqualGroupRow {
    let groupCode: String
    let groupName: String
    let subgroupCode: String
    let subgroupName: String
}

enum CiqualSource {
    /// Ciqual writes "no sub-sub-group" as "000000" and a missing label as "-".
    static func isRealCode(_ code: String) -> Bool {
        !code.isEmpty && !code.allSatisfy { $0 == "0" }
    }

    static func readConstituents(_ url: URL) throws -> [String: String] {
        var names: [String: String] = [:]
        try XMLRowReader.read(file: url, rowElement: "CONST") { row in
            if let code = row["const_code"] { names[code] = row["const_nom_fr"] ?? "" }
        }
        return names
    }

    static func readGroups(_ url: URL) throws -> [CiqualGroupRow] {
        var groups: [CiqualGroupRow] = []
        try XMLRowReader.read(file: url, rowElement: "ALIM_GRP") { row in
            groups.append(
                CiqualGroupRow(
                    groupCode: row["alim_grp_code"] ?? "", groupName: row["alim_grp_nom_fr"] ?? "",
                    subgroupCode: row["alim_ssgrp_code"] ?? "", subgroupName: row["alim_ssgrp_nom_fr"] ?? ""
                )
            )
        }
        return groups
    }

    static func readFoods(_ url: URL) throws -> [CiqualFoodRow] {
        var foods: [CiqualFoodRow] = []
        try XMLRowReader.read(file: url, rowElement: "ALIM") { row in
            guard let code = row["alim_code"], !code.isEmpty else { return }
            foods.append(
                CiqualFoodRow(
                    code: code, name: row["alim_nom_fr"] ?? "",
                    groupCode: row["alim_grp_code"] ?? "", subgroupCode: row["alim_ssgrp_code"] ?? ""
                )
            )
        }
        // Numeric order, so that ids are the same on every run.
        return foods.sorted { (Int($0.code) ?? .max, $0.code) < (Int($1.code) ?? .max, $1.code) }
    }

    /// Reads the composition file once, keeping only the constituents the database needs.
    /// Returns values keyed by food code then constituent code, and the values that could not
    /// be parsed (the caller decides to fail).
    static func readComposition(
        _ url: URL, wantedCodes: Set<String>, knownFoods: Set<String>
    ) throws -> (values: [String: [String: NutrientValue]], unparsable: [String], unknownFoods: [String]) {
        var values: [String: [String: NutrientValue]] = [:]
        var unparsable: [String] = []
        var unknown = Set<String>()
        try XMLRowReader.read(file: url, rowElement: "COMPO") { row in
            guard let food = row["alim_code"], let constituent = row["const_code"] else { return }
            guard knownFoods.contains(food) else {
                unknown.insert(food)
                return
            }
            guard wantedCodes.contains(constituent) else { return }
            let text = row["teneur"] ?? ""
            if let value = NutrientValue(ciqualText: text) {
                values[food, default: [:]][constituent] = value
            } else {
                unparsable.append("\(food)/\(constituent): \(text)")
            }
        }
        return (values, unparsable, unknown.sorted())
    }
}
