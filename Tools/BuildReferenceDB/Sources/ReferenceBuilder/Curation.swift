import Domain
import Foundation

/// Hand-maintained data layered over Ciqual: search aliases, quick portions and popularity.
/// Three semicolon-separated files in one folder. Each row repeats the Ciqual name of its food
/// so that a wrong code is caught at build time instead of attaching data to the wrong food.
public struct Curation: Sendable, Equatable {
    public struct Alias: Sendable, Equatable {
        public let line: Int
        public let code: String
        public let name: String
        public let alias: String
    }

    public struct Portion: Sendable, Equatable {
        public let line: Int
        public let code: String
        public let name: String
        public let label: String
        public let grams: Double
        public let isDefault: Bool
    }

    public struct Popularity: Sendable, Equatable {
        public let line: Int
        public let code: String
        public let name: String
        public let value: Int
    }

    public static let aliasesFile = "aliases.csv"
    public static let portionsFile = "portions.csv"
    public static let popularityFile = "popularity.csv"

    public var aliases: [Alias] = []
    public var portions: [Portion] = []
    public var popularity: [Popularity] = []

    public init() {}

    /// Reads the three files of `directory`; a missing file is an error (an empty one is fine).
    public static func load(from directory: URL) throws -> Curation {
        var curation = Curation()
        for row in try rows(in: directory, file: aliasesFile, header: ["code", "name", "alias"]) {
            let alias = row.fields[2]
            guard !FoodTextNormalizer.normalize(alias).isEmpty else {
                throw BuildError.curation(file: aliasesFile, line: row.line, reason: "alias \"\(alias)\" has no searchable word")
            }
            curation.aliases.append(Alias(line: row.line, code: row.fields[0], name: row.fields[1], alias: alias))
        }
        for row in try rows(in: directory, file: portionsFile, header: ["code", "name", "label", "grams", "default"]) {
            guard let grams = Double(row.fields[3]), grams.isFinite, grams > 0 else {
                throw BuildError.curation(file: portionsFile, line: row.line, reason: "grams must be a number above 0, found \"\(row.fields[3])\"")
            }
            guard ["0", "1"].contains(row.fields[4]) else {
                throw BuildError.curation(file: portionsFile, line: row.line, reason: "default must be 0 or 1, found \"\(row.fields[4])\"")
            }
            curation.portions.append(Portion(
                line: row.line, code: row.fields[0], name: row.fields[1], label: row.fields[2],
                grams: grams, isDefault: row.fields[4] == "1"
            ))
        }
        for row in try rows(in: directory, file: popularityFile, header: ["code", "name", "popularity"]) {
            guard let value = Int(row.fields[2]), (0...100).contains(value) else {
                throw BuildError.curation(file: popularityFile, line: row.line, reason: "popularity must be a whole number from 0 to 100, found \"\(row.fields[2])\"")
            }
            curation.popularity.append(Popularity(line: row.line, code: row.fields[0], name: row.fields[1], value: value))
        }
        try curation.checkDuplicates()
        return curation
    }

    private func checkDuplicates() throws {
        var seenAliases = Set<String>()
        for item in aliases where !seenAliases.insert("\(item.code)|\(item.alias.lowercased())").inserted {
            throw BuildError.curation(file: Self.aliasesFile, line: item.line, reason: "alias \"\(item.alias)\" is listed twice for \(item.code)")
        }
        var seenLabels = Set<String>()
        var defaults = Set<String>()
        for item in portions {
            if !seenLabels.insert("\(item.code)|\(item.label.lowercased())").inserted {
                throw BuildError.curation(file: Self.portionsFile, line: item.line, reason: "portion \"\(item.label)\" is listed twice for \(item.code)")
            }
            if item.isDefault, !defaults.insert(item.code).inserted {
                throw BuildError.curation(file: Self.portionsFile, line: item.line, reason: "\(item.code) has two default portions")
            }
        }
        var seenCodes = Set<String>()
        for item in popularity where !seenCodes.insert(item.code).inserted {
            throw BuildError.curation(file: Self.popularityFile, line: item.line, reason: "\(item.code) has two popularity values")
        }
    }

    private struct Row {
        let line: Int
        let fields: [String]
    }

    /// Data rows of one file. Blank lines and lines starting with `#` are skipped; the first other
    /// line must be the header.
    private static func rows(in directory: URL, file: String, header: [String]) throws -> [Row] {
        let url = directory.appending(path: file)
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            throw BuildError.curation(file: file, line: 0, reason: "file not found or not UTF-8 in \(directory.path)")
        }
        var result: [Row] = []
        var sawHeader = false
        for (index, raw) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let line = index + 1
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            let fields = trimmed.split(separator: ";", omittingEmptySubsequences: false).map {
                $0.trimmingCharacters(in: .whitespaces)
            }
            if !sawHeader {
                guard fields == header else {
                    throw BuildError.curation(file: file, line: line, reason: "header must be \(header.joined(separator: ";"))")
                }
                sawHeader = true
                continue
            }
            guard fields.count == header.count else {
                throw BuildError.curation(file: file, line: line, reason: "expected \(header.count) fields, found \(fields.count)")
            }
            guard fields.allSatisfy({ !$0.isEmpty }) else {
                throw BuildError.curation(file: file, line: line, reason: "a field is empty")
            }
            result.append(Row(line: line, fields: fields))
        }
        guard sawHeader else { throw BuildError.curation(file: file, line: 0, reason: "header line missing") }
        return result
    }
}
