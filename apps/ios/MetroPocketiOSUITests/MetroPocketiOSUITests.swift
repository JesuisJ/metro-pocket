import XCTest

/// Real UI tests on the iOS Simulator: XCUITest taps and types like a user (no model shortcuts).
/// Screenshots are attached to the result bundle (keepAlways) and exported by scripts/test-ios-ui.sh.
final class MetroPocketiOSUITests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    func launch(_ args: [String] = []) {
        app.launchArguments = ["--reset", "--pause"] + args
        app.launch()
    }

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// Taps an element, scrolling until it is fully above the bottom tab bar (an element behind the
    /// tab bar still reports isHittable, but the tap would land on the tab).
    func tapScrolling(_ e: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let tabTop = app.buttons["tab-home"].frame.minY
        var tries = 0
        while !(e.exists && e.isHittable && e.frame.maxY < tabTop - 4) && tries < 12 {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)))
            tries += 1
        }
        XCTAssertTrue(e.isHittable && e.frame.maxY < tabTop, "not reachable: \(e)", file: file, line: line)
        e.tap()
    }

    var locationSwitch: XCUIElement { app.descendants(matching: .any)["settings-location"].firstMatch }

    func bubble() -> String { app.staticTexts["mochi-bubble"].label }

    func scrollToTop() { for _ in 0..<4 { app.swipeDown() } }

    // 1. Tabs, DEMO badge, language switch, Route details
    func testTabsLanguageAndRoute() {
        launch(["--lang", "fr"])
        XCTAssertTrue(app.staticTexts["mochi-bubble"].waitForExistence(timeout: 10))
        XCTAssertEqual(bubble(), "Prépare-toi !")
        XCTAssertTrue(app.staticTexts["demo-badge"].exists, "DEMO badge must always be visible")
        XCTAssertEqual(app.staticTexts["countdown"].label.contains("18"), true)
        shot("01-home-fr")

        app.buttons["tab-route"].tap()
        XCTAssertTrue(app.staticTexts["Correspondance · 7 min"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Les heures marquées +1 sont après minuit (le lendemain)."].exists)
        XCTAssertTrue(app.staticTexts["demo-badge"].exists)
        shot("02-route-fr")

        app.buttons["tab-settings"].tap()
        XCTAssertTrue(app.buttons["lang-en"].waitForExistence(timeout: 5))
        shot("03-settings-fr")
        app.buttons["lang-en"].tap()
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 5))
        app.buttons["tab-home"].tap()
        XCTAssertEqual(bubble(), "Get ready!")
        XCTAssertTrue(app.staticTexts["Last ride home"].exists)
        shot("04-home-en")

        // Gear in the top bar also opens Settings
        app.buttons["gear"].tap()
        XCTAssertTrue(app.buttons["lang-fr"].waitForExistence(timeout: 5))
    }

    // 2. All 6 Mochi states via the Demo tools in Settings
    func testAllSixMochiStatesFromDemoTools() {
        launch(["--lang", "fr"])
        let expected = ["IDLE": "Tu as le temps !", "READY": "Prépare-toi !", "RUN": "Pars maintenant !",
                        "DEADLINE_PASSED": "Vérifie ton trajet.", "MISSED": "Dernier trajet manqué.", "UNKNOWN": "J’attends les infos…"]
        for state in ["IDLE", "READY", "RUN", "DEADLINE_PASSED", "MISSED", "UNKNOWN"] {
            app.buttons["tab-settings"].tap()
            tapScrolling(app.buttons["scenario-\(state)"])
            if state == "IDLE" { shot("05-demo-tools") }
            app.buttons["tab-home"].tap()
            XCTAssertTrue(app.staticTexts["mochi-bubble"].waitForExistence(timeout: 5))
            XCTAssertEqual(bubble(), expected[state], state)
            XCTAssertTrue(app.staticTexts["demo-badge"].exists)
            let cd = app.staticTexts["countdown"].label
            if state == "UNKNOWN" || state == "MISSED" {
                XCTAssertTrue(cd.contains("--"), "\(state) must not show a time: \(cd)")
            } else {
                XCTAssertFalse(cd.contains("--"), state)
            }
            shot("06-state-\(state)")
        }
        // A situation scenario too (DST autumn)
        app.buttons["tab-settings"].tap()
        tapScrolling(app.buttons["scenario-dst-autumn"])
        app.buttons["tab-home"].tap()
        XCTAssertEqual(bubble(), "Pars maintenant !")
    }

    // 2b. The 8 situation scenarios (all 10 fixtures are covered with the 6 states above)
    func testAllDemoSituations() {
        launch(["--lang", "fr"])
        func has(_ s: String) -> Bool {
            app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", s)).firstMatch.waitForExistence(timeout: 3)
        }
        // id → (bubble, minutes shown or nil for "--", text that must be visible)
        let cases: [(String, String, String?, String?)] = [
            ("after-midnight", "Prépare-toi !", "15", nil),
            ("dst-spring", "Prépare-toi !", "15", nil),
            ("dst-autumn", "Pars maintenant !", "5", nil),
            ("transfer-fail", "J’attends les infos…", nil, "Correspondance impossible dans les données"),
            ("no-route", "J’attends les infos…", nil, "Aucun trajet trouvé vers la maison"),
            ("permission-denied", "J’attends les infos…", nil, "Position refusée"),
            ("api-error", "J’attends les infos…", nil, "Erreur de la source de données"),
            ("stale-data", "Prépare-toi !", "18", "Données anciennes"),
        ]
        for (id, bubbleText, minutes, text) in cases {
            app.buttons["tab-settings"].tap()
            tapScrolling(app.buttons["scenario-\(id)"])
            app.buttons["tab-home"].tap()
            XCTAssertTrue(app.staticTexts["mochi-bubble"].waitForExistence(timeout: 5))
            XCTAssertEqual(bubble(), bubbleText, id)
            XCTAssertTrue(app.staticTexts["demo-badge"].exists, id)
            let cd = app.staticTexts["countdown"].label
            if let minutes { XCTAssertTrue(cd.contains(minutes) && !cd.contains("--"), "\(id): \(cd)") }
            else { XCTAssertTrue(cd.contains("--"), "\(id) must not show a time: \(cd)") }
            if let text { XCTAssertTrue(has(text), "\(id): missing “\(text)”") }
            shot("10-situation-\(id)")
        }
    }

    // 3. Settings typed by the user survive an app relaunch
    func testSettingsPersistAfterRelaunch() {
        launch(["--lang", "fr"])
        app.buttons["tab-settings"].tap()
        let addr = app.textFields["settings-address"]
        XCTAssertTrue(addr.waitForExistence(timeout: 5))
        // Address search is not connected: the control says so and cannot be used; manual entry + save is the path.
        let search = app.buttons["settings-search"]
        XCTAssertTrue(search.exists)
        XCTAssertFalse(search.isEnabled, "search must be visibly unavailable, not a dead button")
        XCTAssertEqual(search.label, "Recherche indisponible")
        XCTAssertTrue(app.staticTexts["settings-search-note"].label.contains("Saisis l’adresse à la main, puis enregistre."))
        addr.tap()
        addr.typeText("1 rue du Test, 75000 Paris\n")
        locationSwitch.tap()
        let manual = app.textFields["settings-manual"]
        XCTAssertTrue(manual.waitForExistence(timeout: 5))
        manual.tap()
        manual.typeText("Nation\n")
        app.buttons["lang-en"].tap()
        XCTAssertEqual(app.staticTexts["settings-status"].label, "Unsaved changes.")
        tapScrolling(app.buttons["settings-save"])
        XCTAssertEqual(app.staticTexts["settings-status"].label, "Saved on this device.")
        shot("07-settings-saved")

        app.terminate()
        app.launchArguments = ["--pause"]   // no --reset: read what was saved
        app.launch()
        XCTAssertTrue(app.staticTexts["Nation"].waitForExistence(timeout: 10), "origin restored")
        XCTAssertEqual(bubble(), "Get ready!", "language restored")
        app.buttons["tab-settings"].tap()
        XCTAssertEqual(app.textFields["settings-address"].value as? String, "1 rue du Test, 75000 Paris")
        XCTAssertEqual(app.textFields["settings-manual"].value as? String, "Nation")
        shot("08-settings-after-relaunch")
    }

    // 4. The software keyboard does not cover the focused field; it can be dismissed
    func testKeyboardDoesNotCoverTheField() {
        launch(["--lang", "fr"])
        app.buttons["tab-settings"].tap()
        locationSwitch.tap()      // shows the manual-station field (lower on screen)
        let manual = app.textFields["settings-manual"]
        XCTAssertTrue(manual.waitForExistence(timeout: 5))
        manual.tap()
        let keyboard = app.keyboards.firstMatch
        if keyboard.waitForExistence(timeout: 5) {
            XCTAssertLessThanOrEqual(manual.frame.maxY, keyboard.frame.minY + 1, "field hidden by keyboard")
            manual.typeText("Bastille")
            shot("09-settings-keyboard")
            manual.typeText("\n")                     // Done/Return dismisses the keyboard
            XCTAssertFalse(keyboard.waitForExistence(timeout: 2) && keyboard.isHittable)
        } else {
            // Hardware keyboard connected in the simulator: no software keyboard to check.
            shot("09-settings-no-software-keyboard")
            XCTFail("software keyboard did not appear (hardware keyboard mode?)")
        }
    }
}
