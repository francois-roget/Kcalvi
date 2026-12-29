import Foundation

/// Streams a Ciqual XML file and hands over one `[child tag: trimmed text]` dictionary per
/// `rowElement`. The composition file is 66 MB: it is never loaded whole.
enum XMLRowReader {
    static func read(file url: URL, rowElement: String, handle: @escaping ([String: String]) throws -> Void) throws {
        guard let stream = InputStream(url: url) else {
            throw BuildError.xmlParsing(file: url.lastPathComponent, reason: "file cannot be opened")
        }
        let parser = XMLParser(stream: stream)
        let delegate = RowDelegate(rowElement: rowElement, handle: handle)
        parser.delegate = delegate
        let finished = parser.parse()
        if let error = delegate.handlerError { throw error }
        if !finished {
            throw BuildError.xmlParsing(
                file: url.lastPathComponent, reason: parser.parserError?.localizedDescription ?? "invalid XML"
            )
        }
    }
}

private final class RowDelegate: NSObject, XMLParserDelegate {
    let rowElement: String
    let handle: ([String: String]) throws -> Void
    var handlerError: (any Error)?

    private var inRow = false
    private var row: [String: String] = [:]
    private var field: String?
    private var text = ""

    init(rowElement: String, handle: @escaping ([String: String]) throws -> Void) {
        self.rowElement = rowElement
        self.handle = handle
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]) {
        if name == rowElement {
            inRow = true
            row = [:]
        } else if inRow {
            field = name
            text = ""
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if field != nil { text += string }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if name == rowElement {
            inRow = false
            do {
                try handle(row)
            } catch {
                handlerError = error
                parser.abortParsing()
            }
        } else if inRow, name == field {
            // An element such as `<min missing=" " />` has no text: it reads as "".
            row[name] = text.trimmingCharacters(in: .whitespacesAndNewlines)
            field = nil
        }
    }
}
