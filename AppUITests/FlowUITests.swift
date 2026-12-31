import XCTest

/// End-to-end flows that replace the Maestro ones (technical specs 16.2). Each launches the app
/// with the debug sample data (`-seed-sample-data`): a profile, a few foods and a month of entries.
@MainActor
final class FlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-reset-data", "-seed-sample-data"]
        app.launch()
    }

    // MARK: Helpers

    private func tab(_ name: String) {
        let button = app.tabBars.buttons[name]
        XCTAssertTrue(button.waitForExistence(timeout: 10), "Tab \(name) missing")
        button.tap()
    }

    /// Types into the n-th text field of the front sheet and leaves the keyboard open.
    private func type(_ text: String, intoField index: Int) {
        let field = app.textFields.element(boundBy: index)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Field \(index) missing")
        field.tap()
        field.typeText(text)
    }

    private func tapSave(_ label: String = "Enregistrer") {
        // The keypad can cover the button: dismiss it by dragging the form. Without a keypad a
        // downward swipe would close the sheet itself.
        if app.keyboards.count > 0 { app.swipeDown() }
        let button = app.buttons[label]
        for _ in 0..<4 where !button.isHittable { app.swipeUp() }
        XCTAssertTrue(button.waitForExistence(timeout: 5), "\(label) missing")
        button.tap()
    }

    /// An element whose accessibility label contains `text` (merged rows read "title, detail",
    /// and French numbers use a no-break space as thousands separator).
    private func element(containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    // MARK: Flows

    func testCreateFoodAppearsInLibrary() {
        tab("Bibliothèque")
        app.navigationBars.buttons["Ajouter"].tap()
        app.buttons["Nouvel aliment"].tap()
        type("Poulet UITest", intoField: 0)
        type("165", intoField: 1)
        type("31", intoField: 2)
        type("0", intoField: 3)
        type("4", intoField: 4)
        tapSave()
        XCTAssertTrue(app.staticTexts["Poulet UITest"].waitForExistence(timeout: 5), "The new food is not listed")
    }

    func testRecordWeightFromProgress() {
        tab("Progression")
        let record = app.buttons["Enregistrer une pesée"]
        for _ in 0..<5 where !record.isHittable { app.swipeUp() }
        record.tap()
        app.buttons["+0,5"].tap()
        app.buttons["Enregistrer la pesée"].tap()
        XCTAssertTrue(app.staticTexts["Pesée enregistrée"].waitForExistence(timeout: 5), "No confirmation after saving the weighing")
    }

    /// Regression check for "the carb goal I set in the settings does not reach the Today circle".
    func testManualCarbGoalReachesTheTodayScreen() {
        tab("Aujourd'hui")
        XCTAssertTrue(element(containing: "160 g").waitForExistence(timeout: 5), "Sample carb goal should start at 160 g")
        tab("Progression")
        app.navigationBars.buttons["Réglages"].tap()
        let goals = element(containing: "Mes objectifs")
        XCTAssertTrue(goals.waitForExistence(timeout: 5))
        goals.tap()
        app.buttons["Manuel"].tap()
        // Protein, carbs and fat each have an increase button, in that order.
        let increase = app.buttons.matching(identifier: "Augmenter de 5 grammes")
        XCTAssertEqual(increase.count, 3)
        increase.element(boundBy: 1).tap()
        app.buttons["Enregistrer"].tap()
        tab("Aujourd'hui")
        XCTAssertTrue(element(containing: "165 g").waitForExistence(timeout: 5), "The new carb goal did not reach Today")
    }

    func testLeavingGoalsWithUnsavedChangesAsksFirst() {
        tab("Progression")
        app.navigationBars.buttons["Réglages"].tap()
        element(containing: "Mes objectifs").tap()
        // Nothing edited yet: going back leaves straight away.
        app.navigationBars.buttons["Retour"].tap()
        XCTAssertTrue(app.navigationBars["Réglages"].waitForExistence(timeout: 5), "Back with no change should leave")

        element(containing: "Mes objectifs").tap()
        app.buttons["Manuel"].tap()
        app.buttons.matching(identifier: "Augmenter de 5 grammes").element(boundBy: 1).tap()
        app.navigationBars.buttons["Retour"].tap()
        XCTAssertTrue(app.staticTexts["Abandonner les modifications ?"].waitForExistence(timeout: 5), "No warning about unsaved changes")

        // Keep editing: still on the goals screen, the edit is kept.
        app.buttons["Continuer à modifier"].tap()
        XCTAssertTrue(app.buttons["Enregistrer"].waitForExistence(timeout: 5))

        // Discard: back on the settings, and Today keeps the old carb goal.
        app.navigationBars.buttons["Retour"].tap()
        app.buttons["Abandonner"].tap()
        XCTAssertTrue(app.navigationBars["Réglages"].waitForExistence(timeout: 5), "Discarding should leave the screen")
        tab("Aujourd'hui")
        XCTAssertTrue(element(containing: "160 g").waitForExistence(timeout: 5))
        XCTAssertFalse(element(containing: "165 g").exists, "A discarded change reached Today")
    }

    func testSettingsGoalStepperChangesTheGoal() {
        tab("Progression")
        app.navigationBars.buttons["Réglages"].tap()
        XCTAssertTrue(element(containing: "600 kcal").waitForExistence(timeout: 5))
        app.buttons["Augmenter de 50 calories"].tap()
        XCTAssertTrue(element(containing: "650 kcal").waitForExistence(timeout: 5), "The goal did not move by 50")
        app.buttons["Diminuer de 50 calories"].tap()
        XCTAssertTrue(element(containing: "600 kcal").waitForExistence(timeout: 5))
    }

    func testSettingsShowsCiqualCreditAndLicence() {
        tab("Progression")
        app.navigationBars.buttons["Réglages"].tap()
        element(containing: "Origine des valeurs nutritionnelles").tap()
        XCTAssertTrue(element(containing: "Anses. Table de composition nutritionnelle Ciqual").waitForExistence(timeout: 5), "No Ciqual credit")
        XCTAssertTrue(element(containing: "3 novembre 2025").exists, "No update date")
        XCTAssertTrue(element(containing: "Licence Ouverte v2.0").exists, "No licence")
        XCTAssertTrue(app.links["Lire la licence"].exists || app.buttons["Lire la licence"].exists, "No licence link")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Réglages"].waitForExistence(timeout: 5), "Back did not return to the settings")
    }

    func testResetAppAsksForConfirmationThenRestartsOnboarding() {
        tab("Progression")
        app.navigationBars.buttons["Réglages"].tap()
        element(containing: "Réinitialiser l'application").tap()
        // Cancelling must leave everything in place.
        XCTAssertTrue(app.buttons["Tout effacer"].waitForExistence(timeout: 5), "No confirmation dialog")
        app.buttons["Annuler"].tap()
        XCTAssertTrue(app.buttons["Tout effacer"].waitForNonExistence(timeout: 5), "The alert did not dismiss")
        XCTAssertTrue(app.navigationBars["Réglages"].exists, "Cancelling left the settings screen")
        element(containing: "Réinitialiser l'application").tap()
        app.buttons["Tout effacer"].tap()
        XCTAssertTrue(app.buttons["Commencer"].waitForExistence(timeout: 10), "Onboarding did not restart after the reset")
    }

    func testAddFoodToJournalFromToday() {
        tab("Aujourd'hui")
        app.navigationBars.buttons["Ajouter"].tap()
        app.buttons["Ajouter un repas"].tap()
        let banana = element(containing: "Banane")
        XCTAssertTrue(banana.waitForExistence(timeout: 5), "The sample food is not offered")
        banana.tap()
        let add = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ajouter au'")).firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 5), "The quantity sheet did not open")
        add.tap()
        XCTAssertTrue(element(containing: "Ajouté").waitForExistence(timeout: 5), "No confirmation after adding to the journal")
    }

    /// Sprint 9: a Ciqual result opens the quantity sheet with its source, is copied into
    /// "Mes aliments" when added, and is not copied a second time.
    func testAddCiqualFoodToJournalCopiesItOnce() {
        for round in 1...2 {
            tab("Aujourd'hui")
            app.navigationBars.buttons["Ajouter"].tap()
            app.buttons["Ajouter un repas"].tap()
            let search = app.searchFields.firstMatch
            XCTAssertTrue(search.waitForExistence(timeout: 5), "Search field missing")
            search.tap()
            search.typeText("riz blanc cuit")
            XCTAssertTrue(element(containing: "Table de composition nutritionnelle").waitForExistence(timeout: 10), "No Ciqual section")
            let rice = element(containing: "Riz blanc, cuit")
            XCTAssertTrue(rice.waitForExistence(timeout: 5), "The Ciqual rice is not offered")
            rice.tap()
            let note = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Source : table Ciqual'")).firstMatch
            if round == 1 {
                XCTAssertTrue(note.waitForExistence(timeout: 5), "The source note is missing on a new copy")
            }
            let add = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ajouter au'")).firstMatch
            XCTAssertTrue(add.waitForExistence(timeout: 5), "The quantity sheet did not open")
            if round == 2 { XCTAssertFalse(note.exists, "A food already in the library must not show the copy note") }
            add.tap()
            XCTAssertTrue(element(containing: "Ajouté").waitForExistence(timeout: 5), "No confirmation after adding")
        }
        tab("Bibliothèque")
        let search = app.searchFields.firstMatch
        search.tap()
        search.typeText("Riz blanc, cuit")
        let copies = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Riz blanc, cuit'"))
        XCTAssertTrue(copies.firstMatch.waitForExistence(timeout: 5), "The copy is not in the library")
        XCTAssertEqual(copies.count, 1, "The Ciqual food was copied twice")
    }

    /// Sprint 9: the library menu opens the Ciqual picker, "Voir plus" adds rows, and adding
    /// copies the food into "Mes aliments".
    func testLibraryPickerAddsCiqualFood() {
        tab("Bibliothèque")
        app.navigationBars.buttons["Ajouter"].tap()
        app.buttons["Ajouter depuis Ciqual"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5), "The Ciqual picker did not open")
        search.tap()
        search.typeText("riz")
        let more = app.buttons["Voir plus de résultats Ciqual"]
        XCTAssertTrue(more.waitForExistence(timeout: 10), "No \"Voir plus\" after a broad search")
        func riceLabels() -> Set<String> {
            Set(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Riz'")).allElementsBoundByIndex.map(\.label))
        }
        // The keypad covers the lower rows: its search key closes it.
        // The search key is not always hittable in a full run, so send Return to the field instead.
        search.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "The keypad did not close")
        for _ in 0..<4 { app.swipeUp() }
        let before = riceLabels()
        XCTAssertTrue(more.isHittable, "The more-results button is not reachable")
        more.tap()
        var grew = false
        for _ in 0..<6 where !grew {
            app.swipeUp()
            grew = !riceLabels().subtracting(before).isEmpty
        }
        XCTAssertTrue(grew, "Tapping more results did not add rows")

        search.tap()
        search.typeText(" blanc cuit")
        let rice = element(containing: "Riz blanc, cuit")
        XCTAssertTrue(rice.waitForExistence(timeout: 10), "The Ciqual rice is not offered")
        rice.tap()
        let add = app.buttons["Ajouter à Mes aliments"]
        XCTAssertTrue(add.waitForExistence(timeout: 5), "The add button is missing")
        add.tap()
        XCTAssertTrue(app.images["Déjà dans Mes aliments"].waitForExistence(timeout: 5), "The row is not marked as added")
        app.buttons["Fermer"].tap()
        XCTAssertTrue(element(containing: "Riz blanc, cuit").waitForExistence(timeout: 5), "The copy is not listed in the library")
    }

    /// Sprint 9 step 6: an alias finds a food whose label lacks the typed words ("crème fraîche"),
    /// and its hand-set portions appear as chips on the quantity sheet.
    func testAliasFindsCiqualFoodAndPortionsAreOffered() {
        tab("Aujourd'hui")
        app.navigationBars.buttons["Ajouter"].tap()
        app.buttons["Ajouter un repas"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5), "Search field missing")
        search.tap()
        search.typeText("crème fraîche")
        let cream = element(containing: "Crème 30% MG, épaisse")
        XCTAssertTrue(cream.waitForExistence(timeout: 10), "The alias did not find the cream")
        cream.tap()
        XCTAssertTrue(app.buttons["1 c. à soupe"].waitForExistence(timeout: 5), "The curated portion is not offered")
        XCTAssertTrue(app.buttons["1 pot"].exists, "The second curated portion is not offered")
    }

    func testCreateRecipeAppearsInLibrary() {
        tab("Bibliothèque")
        app.navigationBars.buttons["Ajouter"].tap()
        app.buttons["Nouvelle recette"].tap()
        type("Recette UITest", intoField: 0)
        app.buttons["+ Ajouter un ingrédient"].tap()
        let skyr = element(containing: "Skyr")
        XCTAssertTrue(skyr.waitForExistence(timeout: 5), "The ingredient picker lists no food")
        skyr.tap()
        // The library's own "Ajouter" stays in the tree behind the sheet: only the sheet's is hittable.
        XCTAssertTrue(app.buttons["Ajouter"].waitForExistence(timeout: 5), "The ingredient quantity step did not open")
        let confirm = app.buttons.matching(identifier: "Ajouter").allElementsBoundByIndex.first { $0.isHittable }
        XCTAssertNotNil(confirm, "No reachable Ajouter button in the ingredient sheet")
        confirm?.tap()
        tapSave()
        XCTAssertTrue(element(containing: "Recette UITest").waitForExistence(timeout: 5), "The new recipe is not listed")
    }

    func testEditQuantityOfAJournalEntry() {
        tab("Journal")
        let row = element(containing: "Granola")
        XCTAssertTrue(row.waitForExistence(timeout: 10), "The sample entry is not in the journal")
        row.tap()
        app.buttons["Modifier la quantité"].tap()
        XCTAssertTrue(app.navigationBars["Modifier l'entrée"].waitForExistence(timeout: 5), "The editor did not open")
        let field = app.textFields.element(boundBy: 0)
        field.tap()
        field.press(forDuration: 1.0)
        if app.menuItems["Tout sélectionner"].waitForExistence(timeout: 2) { app.menuItems["Tout sélectionner"].tap() }
        field.typeText("90")  // the sample entry is 60 g
        // A swipe would drag the half-height sheet away: close the keypad by tapping its title.
        app.navigationBars["Modifier l'entrée"].tap()
        app.buttons["Enregistrer"].tap()
        XCTAssertTrue(element(containing: "Entrée modifiée").waitForExistence(timeout: 5), "No confirmation after editing")
        XCTAssertTrue(element(containing: "90 g").waitForExistence(timeout: 5), "The entry still shows its old quantity")
    }

    func testDeleteAJournalEntry() {
        tab("Journal")
        let row = element(containing: "Granola")
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        app.buttons["Retirer"].tap()
        XCTAssertTrue(element(containing: "Ligne retirée").waitForExistence(timeout: 5), "No confirmation after deleting")
        XCTAssertTrue(row.waitForNonExistence(timeout: 5), "The entry is still listed")
    }

    /// Acceptance: data survives closing and reopening the app (on-disk store, not in-memory).
    func testDataSurvivesRelaunch() {
        tab("Bibliothèque")
        app.navigationBars.buttons["Ajouter"].tap()
        app.buttons["Nouvel aliment"].tap()
        type("Persistant UITest", intoField: 0)
        type("100", intoField: 1)
        tapSave()
        XCTAssertTrue(element(containing: "Persistant UITest").waitForExistence(timeout: 5))
        app.terminate()
        app.launchArguments = ["-seed-sample-data"]  // no reset: the store must come back as it was
        app.launch()
        tab("Bibliothèque")
        XCTAssertTrue(element(containing: "Persistant UITest").waitForExistence(timeout: 10), "The food did not survive a relaunch")
    }
}
