import Foundation

/// Everything that makes the conversion stop. The build fails loudly rather than shipping a
/// database with silently dropped values.
public enum BuildError: Error, Equatable, CustomStringConvertible {
    case missingInputFile(pattern: String, directory: String)
    case ambiguousInputFile(pattern: String, matches: [String])
    case inconsistentEditions([String])
    case xmlParsing(file: String, reason: String)
    case missingConstituent(code: String)
    case unexpectedConstituentUnit(code: String, expected: String, found: String)
    /// `entries` are "alim_code/const_code: <text>"; at most the first 20 are kept.
    case unparsableValues(count: Int, entries: [String])
    case unknownFoodInComposition(count: Int, firstCodes: [String])
    case staleTemporaryFile(path: String)
    /// A problem in a curation file; `line` is 0 when the whole file is at fault.
    case curation(file: String, line: Int, reason: String)
    case curatedFoodUnknown(file: String, line: Int, code: String)
    case curatedNameMismatch(file: String, line: Int, code: String, expected: String, found: String)

    public var description: String {
        switch self {
        case .missingInputFile(let pattern, let directory):
            "No file matching \(pattern) in \(directory)"
        case .ambiguousInputFile(let pattern, let matches):
            "Several files match \(pattern): \(matches.joined(separator: ", "))"
        case .inconsistentEditions(let editions):
            "Input files come from different editions: \(editions.joined(separator: ", "))"
        case .xmlParsing(let file, let reason):
            "Cannot read \(file): \(reason)"
        case .missingConstituent(let code):
            "Constituent \(code) is not in the constituents file; Ciqual codes may have changed"
        case .unexpectedConstituentUnit(let code, let expected, let found):
            "Constituent \(code) should be expressed in \(expected) but is \"\(found)\"; Ciqual codes may have changed"
        case .unparsableValues(let count, let entries):
            "\(count) composition value(s) have an unknown format: \(entries.joined(separator: "; "))"
        case .unknownFoodInComposition(let count, let firstCodes):
            "\(count) composition row(s) refer to unknown foods: \(firstCodes.joined(separator: ", "))"
        case .staleTemporaryFile(let path):
            "A leftover temporary file exists at \(path); move it to the Trash and run again"
        case .curation(let file, let line, let reason):
            "\(file)\(line > 0 ? ":\(line)" : ""): \(reason)"
        case .curatedFoodUnknown(let file, let line, let code):
            "\(file):\(line): \(code) is not an exported Ciqual food (wrong code, or excluded for lack of energy)"
        case .curatedNameMismatch(let file, let line, let code, let expected, let found):
            "\(file):\(line): \(code) is \"\(found)\" in Ciqual, not \"\(expected)\""
        }
    }
}
