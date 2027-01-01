import Foundation
import Testing

/// Health data stays on the device: no network code and no logging anywhere in the app sources.
struct PrivacyScanTests {
    @Test func `The app sources have no network code and no logging`() throws {
        let app = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "App")
        let files = try #require(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil))
        var scanned = 0
        for case let file as URL in files where file.pathExtension == "swift" {
            scanned += 1
            let text = try String(contentsOf: file, encoding: .utf8)
            for word in ["URLSession", "URLRequest", "import Network", "CFNetwork", "NWConnection", "WKWebView", "print(", "NSLog", "os_log", "Logger(", "dump("] {
                #expect(!text.contains(word), "\(file.lastPathComponent) uses \(word)")
            }
        }
        #expect(scanned > 20)
    }
}
