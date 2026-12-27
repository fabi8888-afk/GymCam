import XCTest

final class GymCamUITests: XCTestCase {
    private func launch(denied: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        if denied { app.launchArguments.append("--camera-denied") }
        app.launch()
        return app
    }

    func testFormatsAndFrontFallback() {
        let app = launch()
        XCTAssertTrue(app.buttons["shutter"].waitForExistence(timeout: 8))
        app.buttons["openFormat"].tap()
        app.buttons["format-rawNatural"].tap()
        app.buttons["sheetDone"].tap()
        app.buttons["Kamera wechseln"].tap()
        XCTAssertTrue(app.staticTexts["formatFallback"].waitForExistence(timeout: 4))
        app.buttons["shutter"].tap()
        XCTAssertTrue(app.staticTexts["captureNotice"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["captureNotice"].label.contains("gespeichert"))
    }

    func testPresetsAndReset() {
        let app = launch()
        app.buttons["openPresets"].tap()
        app.buttons["preset-Gym Dark"].tap()
        app.buttons["sheetDone"].tap()
        XCTAssertTrue(app.buttons["openPresets"].label.contains("Gym Dark"))
        app.buttons["openSettings"].tap()
        app.switches["Drittelraster"].tap()
        app.buttons["Einstellungen zurücksetzen"].tap()
        app.buttons["Zurücksetzen"].tap()
        XCTAssertEqual(app.switches["Drittelraster"].value as? String, "0")
    }

    func testTimerAndIntervalConfiguration() {
        let app = launch()
        app.buttons["drive-timer"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Vorgaben'")).firstMatch.tap()
        app.buttons["1 s"].tap()
        app.buttons["sheetDone"].tap()
        app.buttons["shutter"].tap()
        XCTAssertTrue(app.staticTexts["captureNotice"].waitForExistence(timeout: 5))
        app.buttons["drive-interval"].tap()
        app.switches["Bis zum Abbruch"].tap()
        app.buttons["sheetDone"].tap()
        app.buttons["shutter"].tap()
        app.buttons["Pausieren"].tap()
        XCTAssertTrue(app.staticTexts["Pausiert"].exists)
        app.buttons["Fortsetzen"].tap()
        app.buttons["shutter"].tap()
        XCTAssertTrue(app.buttons["drive-single"].isEnabled)
    }

    func testPermissionDenied() {
        let app = launch(denied: true)
        XCTAssertTrue(app.staticTexts["cameraState"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["cameraState"].label, "Kamerazugriff fehlt")
        XCTAssertFalse(app.buttons["shutter"].isEnabled)
    }
}
