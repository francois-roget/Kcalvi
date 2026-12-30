import Foundation
import ReferenceBuilder

// Usage: build-reference-db <ciqual-xml-folder> <output.sqlite> [<curation-folder>]
// The curation folder holds aliases.csv, portions.csv and popularity.csv (see Curation.swift).
// Writes the database and, next to it, `<output>.report.md`.
let arguments = CommandLine.arguments
guard arguments.count == 3 || arguments.count == 4 else {
    FileHandle.standardError.write(Data("Usage: build-reference-db <ciqual-xml-folder> <output.sqlite> [<curation-folder>]\n".utf8))
    exit(64)
}
let input = URL(filePath: arguments[1], directoryHint: .isDirectory)
let output = URL(filePath: arguments[2])
do {
    let curation = arguments.count == 4
        ? try Curation.load(from: URL(filePath: arguments[3], directoryHint: .isDirectory))
        : Curation()
    let report = try ReferenceBuilder().build(inputDirectory: input, output: output, curation: curation)
    let text = report.rendered()
    try text.write(to: output.appendingPathExtension("report.md"), atomically: true, encoding: .utf8)
    print(text)
} catch {
    FileHandle.standardError.write(Data("Conversion failed: \(error)\n".utf8))
    exit(1)
}
