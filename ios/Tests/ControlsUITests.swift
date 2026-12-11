import XCTest

final class ControlsUI: XCTestCase {
    func testFirstLaunchTutorialContinuesSameClassicRun() {
        let app = XCUIApplication()
        app.launch()
        let welcome = app.buttons["tutorial-start"]
        XCTAssertTrue(welcome.waitForExistence(timeout: 6))
        welcome.tap()

        let step = app.staticTexts["tutorial-step"]
        XCTAssertEqual(step.label, "오른쪽으로 한 칸")
        let hint = app.descendants(matching: .any)["tutorial-gesture-hint"].firstMatch
        XCTAssertTrue(hint.waitForExistence(timeout: 5), "Idle tutorial should show a finger guide")
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Tutorial idle finger and focused board"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        let pad = app.descendants(matching: .any)["arcade-touch-pad"].firstMatch
        let point = pad.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
        point.tap()
        XCTAssertEqual(step.label, "오른쪽으로 한 칸", "An unrelated action must not advance the lesson")
        point.press(forDuration: 0.01, thenDragTo: point.withOffset(CGVector(dx: 45, dy: 0)))
        XCTAssertEqual(step.label, "블록 돌리기")
        point.tap()
        XCTAssertEqual(step.label, "한 칸 내리기")
        point.press(forDuration: 0.28, thenDragTo: point.withOffset(CGVector(dx: 0, dy: 18)),
                    withVelocity: .slow, thenHoldForDuration: 0)
        XCTAssertEqual(step.label, "즉시 낙하")
        point.press(forDuration: 0.005, thenDragTo: point.withOffset(CGVector(dx: 0, dy: 66)),
                    withVelocity: .fast, thenHoldForDuration: 0)
        let cleared = app.descendants(matching: .any)["tutorial-first-line"].firstMatch
        XCTAssertTrue(cleared.waitForExistence(timeout: 7), "The guided drop should actually clear one line")
        let settings = app.buttons["hud-settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 6))
        XCTAssertFalse(step.exists)
        XCTAssertFalse(app.buttons["start"].exists, "The game must not go back to the main menu")

        settings.tap()
        app.buttons["settings-menu"].tap()
        XCTAssertTrue(app.buttons["resume"].waitForExistence(timeout: 6))
        app.terminate()
        app.launch()
        XCTAssertFalse(welcome.exists)
        XCTAssertTrue(app.buttons["resume"].waitForExistence(timeout: 6))

        let help = app.buttons["home-help"]
        if !help.isHittable { app.scrollViews.firstMatch.swipeUp() }
        if !help.isHittable { app.scrollViews.firstMatch.swipeUp() }
        help.tap()
        app.buttons["help-tutorial"].tap()
        XCTAssertEqual(step.label, "오른쪽으로 한 칸")
        app.buttons["tutorial-skip-lesson"].tap()
        settings.tap()
        app.buttons["settings-menu"].tap()
        XCTAssertTrue(app.buttons["resume"].waitForExistence(timeout: 5))
    }

    func testLegacyKeypadPreferenceNoLongerChangesTouchControls() {
        let app = XCUIApplication()
        app.launchArguments = ["-tutorialFinishedV1", "YES", "-joystickControls", "YES"]
        app.launch()
        app.buttons["start"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["arcade-touch-pad"].firstMatch.exists)
        XCTAssertFalse(app.buttons["keypad-left"].exists)
        XCTAssertFalse(app.buttons["keypad-hard-drop"].exists)
        app.buttons["hud-settings"].tap()
        XCTAssertFalse(app.buttons["controls-keypad"].exists)
        XCTAssertTrue(app.switches["settings-haptics"].exists || app.descendants(matching: .any)["settings-haptics"].firstMatch.exists)
    }
}
