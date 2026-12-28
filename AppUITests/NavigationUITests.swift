import XCTest

/// Taps through the entry points that unit tests cannot reach. The app is launched with the
/// debug sample data (`-seed-sample-data`): a profile, a month of entries and a streak.
@MainActor
final class NavigationUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-reset-data", "-seed-sample-data"]
        app.launch()
    }

    /// Design 2s: an empty day invites to start, and a day with entries does not.
    func testEmptyDayHeroInvitesToStart() {
        XCTAssertFalse(app.staticTexts["Journée à démarrer"].exists, "A day with entries must not read as empty")
        app.terminate()
        app.launchArguments = ["-reset-data", "-seed-sample-data", "-seed-no-today"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Journée à démarrer"].waitForExistence(timeout: 10), "The empty-day caption is missing")
    }

    func testStreakPillOpensBadges() {
        let pill = app.navigationBars.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'jour'")).firstMatch
        XCTAssertTrue(pill.waitForExistence(timeout: 10), "The streak pill is missing from Today")
        pill.tap()
        XCTAssertTrue(app.staticTexts["Série en cours"].waitForExistence(timeout: 5), "Badges screen did not open")
    }

    func testWeeklyBudgetCardOpensBudgetScreen() {
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Budget semaine'")).firstMatch
        for _ in 0..<4 where !card.exists { app.swipeUp() }
        XCTAssertTrue(card.waitForExistence(timeout: 10), "The weekly budget card is missing from Today")
        card.tap()
        XCTAssertTrue(app.navigationBars["Budget de la semaine"].waitForExistence(timeout: 5), "Budget screen did not open")
    }

    func testProgressBadgesSeeAllOpensBadges() {
        app.tabBars.buttons["Progression"].tap()
        let seeAll = app.buttons["Tout voir"]
        for _ in 0..<5 where !seeAll.exists { app.swipeUp() }
        XCTAssertTrue(seeAll.waitForExistence(timeout: 5), "'Tout voir' is missing from Progress")
        seeAll.tap()
        XCTAssertTrue(app.staticTexts["Série en cours"].waitForExistence(timeout: 5), "Badges screen did not open")
    }
}
