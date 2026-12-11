import XCTest

final class VersusLobbyUI: XCTestCase {
    func testLobbyDescribesFullPermanentSteelAndReturnsToSoloMenu() {
        let app = XCUIApplication()
        app.launchArguments = ["-tutorialFinishedV1", "YES"]
        app.launch()
        app.buttons["home-mode-versus"].tap()
        let versus = app.buttons["home-versus"]
        XCTAssertTrue(versus.waitForExistence(timeout: 6))
        versus.tap()
        XCTAssertTrue(app.staticTexts["versus-rules"].label.contains("지울 수 없는"))
        XCTAssertTrue(app.buttons["versus-connect"].exists)
        app.buttons["versus-lobby-back"].tap()
        XCTAssertTrue(app.buttons["home-versus"].exists)
        app.buttons["home-mode-classic"].tap()
        XCTAssertTrue(app.buttons["start"].exists)
    }

    func testLocalEnginePresentationQueuesSteelWithoutAffectingActivePiece() {
        let app = XCUIApplication()
        app.launchArguments = ["-tutorialFinishedV1", "YES", "--versus-local-ui-test"]
        app.launch()
        app.buttons["home-mode-versus"].tap()
        let entry = app.buttons["home-versus"]
        entry.tap()
        app.buttons["versus-connect"].tap()
        let pending = app.staticTexts["versus-pending"]
        XCTAssertTrue(pending.waitForExistence(timeout: 6))
        XCTAssertTrue(pending.label.contains("2"))
        XCTAssertFalse(app.buttons["gameplay-item-bomb"].exists)
        let pad = app.descendants(matching: .any)["arcade-touch-pad"].firstMatch
        let start = pad.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.18))
        start.press(forDuration: 0.005, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 55)),
                    withVelocity: .fast, thenHoldForDuration: 0)
        let steel = app.staticTexts["versus-armored"]
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "2"), object: steel)
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 8), .completed)
        XCTAssertTrue(pending.label.contains("0"))
        app.buttons["versus-leave"].tap()
        app.buttons["versus-leave-confirm"].tap()
        XCTAssertTrue(app.staticTexts["versus-result-title"].waitForExistence(timeout: 5))
        app.buttons["versus-return"].tap()
        XCTAssertTrue(app.buttons["home-versus"].exists)
        app.buttons["home-mode-classic"].tap()
        XCTAssertTrue(app.buttons["start"].exists)
    }
}
