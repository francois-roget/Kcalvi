import Foundation
import GRDB
@testable import ReferenceBuilder

/// A tiny Ciqual export written to a temporary folder, in the real file layout (BOM, padded
/// values, `<min missing=" " />` elements).
struct CiqualFixture {
    struct Food {
        var code: String
        var name: String
        var group = "01"
        var subgroup = "0101"
        /// constituent code to raw `teneur` text; anything absent is written as "-".
        var values: [String: String] = [:]
    }

    static let constituents: [(code: String, name: String)] = [
        ("327", "Energie, Règlement UE N° 1169/2011 (kJ/100 g)"),
        ("328", "Energie, Règlement UE N° 1169/2011 (kcal/100 g)"),
        ("400", "Eau (g/100 g)"),
        ("10004", "Sel chlorure de sodium (g/100 g)"),
        ("25000", "Protéines, N x facteur de Jones (g/100 g)"),
        ("31000", "Glucides (g/100 g)"),
        ("32000", "Sucres (g/100 g)"),
        ("34100", "Fibres alimentaires (g/100 g)"),
        ("40000", "Lipides (g/100 g)"),
        ("40302", "AG saturés (g/100 g)"),
        ("60000", "Alcool (éthanol) (g/100 g)"),
        ("75100", "Cholestérol (mg/100 g)"),
    ]

    var edition = "2025_11_03"
    var foods: [Food]
    var constituentOverrides: [String: String] = [:]
    var dropConstituents: Set<String> = []

    static let sample: [Food] = [
        Food(code: "1000", name: "Crème fraîche épaisse", values: [
            "327": "1200", "328": "290", "25000": "2,2", "31000": "3", "40000": "30", "34100": "traces",
            "32000": "< 0,5", "400": "62", "60000": "0",
        ]),
        Food(code: "1001", name: "Eau du robinet", subgroup: "0102", values: [
            "327": "0", "328": "0", "25000": "0", "31000": "0", "40000": "0", "60000": "0",
        ]),
        // No energy but every macro and alcohol: energy is calculated (4x16,3 + 4x0,83 + 9x21,8).
        Food(code: "1002", name: "Fromage type feta", values: [
            "25000": "16,3", "31000": "0,83", "40000": "21,8", "60000": "0",
        ]),
        // No energy and no alcohol value: must not become zero kcal, so it is excluded.
        Food(code: "1003", name: "Pastis, prêt à boire", values: ["25000": "0", "31000": "0,5", "40000": "0"]),
        // No energy, a macro is missing: excluded.
        Food(code: "1004", name: "Riz précuit", values: ["31000": "28,1", "40000": "1,3", "60000": "0"]),
        // A food without any group ("Dessert (aliment moyen)" in the real file).
        Food(code: "24999", name: "Dessert (aliment moyen)", group: "00", subgroup: "0000", values: [
            "327": "800", "328": "190", "25000": "3", "31000": "30", "40000": "6", "60000": "0",
        ]),
    ]

    init(foods: [Food] = CiqualFixture.sample) {
        self.foods = foods
    }

    /// Writes the five files in a fresh folder and returns it.
    func write() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appending(path: "ciqual-fixture-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try write(constituentsXML, to: "const_\(edition).xml", in: directory)
        try write(groupsXML, to: "alim_grp_\(edition).xml", in: directory)
        try write(foodsXML, to: "alim_\(edition).xml", in: directory)
        try write(compositionXML, to: "compo_\(edition).xml", in: directory)
        return directory
    }

    private func write(_ body: String, to name: String, in directory: URL) throws {
        let xml = "\u{FEFF}<?xml version=\"1.0\" encoding=\"utf-8\" ?>\n<TABLE>\n\(body)</TABLE>\n"
        try xml.write(to: directory.appending(path: name), atomically: true, encoding: .utf8)
    }

    private var constituentsXML: String {
        Self.constituents.filter { !dropConstituents.contains($0.code) }.map { entry in
            let name = constituentOverrides[entry.code] ?? entry.name
            return "   <CONST>\n      <const_code> \(entry.code) </const_code>\n      <const_nom_fr> \(name) </const_nom_fr>\n   </CONST>\n"
        }.joined()
    }

    private var groupsXML: String {
        """
           <ALIM_GRP>
              <alim_grp_code> 01 </alim_grp_code>
              <alim_grp_nom_fr> entrées et plats composés </alim_grp_nom_fr>
              <alim_ssgrp_code> 0101 </alim_ssgrp_code>
              <alim_ssgrp_nom_fr> salades composées et crudités </alim_ssgrp_nom_fr>
              <alim_ssssgrp_code> 000000 </alim_ssssgrp_code>
              <alim_ssssgrp_nom_fr> - </alim_ssssgrp_nom_fr>
           </ALIM_GRP>
           <ALIM_GRP>
              <alim_grp_code> 01 </alim_grp_code>
              <alim_grp_nom_fr> entrées et plats composés </alim_grp_nom_fr>
              <alim_ssgrp_code> 0102 </alim_ssgrp_code>
              <alim_ssgrp_nom_fr> soupes </alim_ssgrp_nom_fr>
              <alim_ssssgrp_code> 000000 </alim_ssssgrp_code>
              <alim_ssssgrp_nom_fr> - </alim_ssssgrp_nom_fr>
           </ALIM_GRP>

        """
    }

    private var foodsXML: String {
        foods.map { food in
            """
               <ALIM>
                  <alim_code> \(food.code) </alim_code>
                  <alim_nom_fr> \(food.name) </alim_nom_fr>
                  <alim_nom_sci missing=" " />
                  <alim_grp_code> \(food.group) </alim_grp_code>
                  <alim_ssgrp_code> \(food.subgroup) </alim_ssgrp_code>
                  <alim_ssssgrp_code> 000000 </alim_ssssgrp_code>
                  <facteur_Jones> 6.25 </facteur_Jones>
               </ALIM>

            """
        }.joined()
    }

    private var compositionXML: String {
        var rows = ""
        for food in foods {
            for entry in Self.constituents {
                let text = (food.values[entry.code] ?? "-").replacingOccurrences(of: "<", with: "&lt;")
                rows += """
                   <COMPO>
                      <alim_code> \(food.code) </alim_code>
                      <const_code> \(entry.code) </const_code>
                      <teneur> \(text) </teneur>
                      <min missing=" " />
                      <max missing=" " />
                      <code_confiance> D </code_confiance>
                      <source_code> 444 </source_code>
                   </COMPO>

                """
            }
        }
        return rows
    }
}

/// Builds the fixture and returns the output path in a fresh folder.
func temporaryOutput() -> URL {
    FileManager.default.temporaryDirectory.appending(path: "ciqual-output-\(UUID().uuidString)/ciqual.sqlite")
}

struct FoodRecord {
    let id: Int64
    let name: String
    let normalized: String
    let groupCode: String?
}

func nutrientRow(_ db: Database, source: String, nutrient: String) throws -> (value: Double?, qualifier: String)? {
    try Row.fetchOne(
        db,
        sql: "SELECT n.value, n.qualifier FROM food_nutrient n JOIN food f ON f.id = n.food_id WHERE f.source_id = ? AND n.nutrient = ?",
        arguments: [source, nutrient]
    ).map { ($0["value"] as Double?, $0["qualifier"] as String) }
}
