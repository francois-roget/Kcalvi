import Domain
import Foundation

/// What the conversion did, for the person who runs it. Printed and saved next to the database.
public struct ConversionReport: Sendable {
    public struct FoodNote: Sendable, Equatable {
        public let code: String
        public let name: String
    }

    public var edition = ""
    public var totalFoods = 0
    public var exportedFoods = 0
    public var constituentsInSource = 0
    public var compositionRowsKept = 0
    /// Foods whose energy was recomputed from macros (qualifier `calculated`).
    public var calculatedEnergy: [FoodNote] = []
    /// Foods left out because the source gives no energy and it cannot be computed.
    public var excludedNoEnergy: [FoodNote] = []
    /// Foods with a group code absent from the groups file (exported without a group).
    public var foodsWithUnknownGroup = 0
    public var groupCount = 0
    /// Qualifier counts per stored constituent (and alcohol, read for the energy formula), over
    /// every food in the source.
    public var qualifierCounts: [(name: String, counts: [NutrientQualifier: Int])] = []
    public var fileSizeBytes = 0
    public var aliasCount = 0
    public var aliasedFoods = 0
    public var portionCount = 0
    public var portionedFoods = 0
    public var popularFoods = 0

    public func rendered() -> String {
        var lines: [String] = []
        lines.append("# Ciqual conversion report")
        lines.append("")
        lines.append("Edition: \(edition)")
        lines.append("Foods in source: \(totalFoods)")
        lines.append("Foods exported: \(exportedFoods)")
        lines.append("Foods excluded (no energy, cannot be computed): \(excludedNoEnergy.count)")
        lines.append("Foods with a calculated energy: \(calculatedEnergy.count)")
        lines.append("Foods without a known group (exported with no category): \(foodsWithUnknownGroup)")
        lines.append("Groups: \(groupCount)")
        lines.append("Constituents in source: \(constituentsInSource)")
        lines.append("Composition rows kept: \(compositionRowsKept)")
        lines.append("Aliases: \(aliasCount) on \(aliasedFoods) foods")
        lines.append("Portions: \(portionCount) on \(portionedFoods) foods")
        lines.append("Foods with a popularity: \(popularFoods)")
        lines.append("File size: \(fileSizeBytes) bytes (\(String(format: "%.2f", Double(fileSizeBytes) / 1_048_576)) MiB)")
        lines.append("")
        lines.append("## Values per constituent (all foods of the source)")
        lines.append("")
        lines.append("| Constituent | measured | trace | lessThan | missing |")
        lines.append("|---|---|---|---|---|")
        for entry in qualifierCounts {
            let c = entry.counts
            lines.append(
                "| \(entry.name) | \(c[.measured] ?? 0) | \(c[.trace] ?? 0) | \(c[.lessThan] ?? 0) | \(c[.missing] ?? 0) |"
            )
        }
        lines.append("")
        lines.append("## Energy calculated from macros (\(calculatedEnergy.count))")
        lines.append("")
        lines.append(contentsOf: calculatedEnergy.map { "- \($0.code) \($0.name)" })
        lines.append("")
        lines.append("## Excluded, no energy (\(excludedNoEnergy.count))")
        lines.append("")
        lines.append(contentsOf: excludedNoEnergy.map { "- \($0.code) \($0.name)" })
        lines.append("")
        return lines.joined(separator: "\n")
    }
}
