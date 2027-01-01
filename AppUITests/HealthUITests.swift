import XCTest

/// Apple Santé switch in Settings, against the scripted fake source (`-fake-health`): the real
/// permission sheet only exists on a device.
@MainActor
final class HealthUITests: XCTestCase {
    func testSwitchStartsOffThenImportsAndReportsTheSync() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-reset-data", "-seed-sample-data", "-fake-health", "-show-settings"]
        app.launch()

        let toggle = app.switches["health-toggle"]
        for _ in 0..<4 where !toggle.exists { app.swipeUp() }
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), "The Apple Santé switch is missing from Settings")
        XCTAssertEqual(toggle.value as? String, "0", "The switch must be off by default")

        toggle.tap()
        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Dernière synchro'")).firstMatch.waitForExistence(timeout: 10),
            "The sync did not report its result"
        )
        XCTAssertEqual(toggle.value as? String, "1")
    }
}
