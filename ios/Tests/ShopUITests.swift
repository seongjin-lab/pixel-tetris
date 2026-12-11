import XCTest

final class ShopUI: XCTestCase {
    private func tapScrolled(_ element: XCUIElement, in app: XCUIApplication) {
        if !element.isHittable { app.scrollViews.firstMatch.swipeUp() }
        if !element.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(element.isHittable)
        if element.isHittable { element.tap() }
    }

    func testShopPurchasesRestorationAndBaseChallenge() {
        let app = XCUIApplication()
        app.launchArguments = ["-tutorialFinishedV1", "YES"]
        app.launch()
        app.buttons["home-shop"].tap()
        XCTAssertTrue(app.buttons["shop-close"].exists)
        let swap = app.buttons["shop-product-swap"]
        let bomb = app.buttons["shop-product-bomb"]
        XCTAssertFalse(swap.isEnabled)
        XCTAssertFalse(bomb.isEnabled)
        app.buttons["shop-close"].tap()
        app.buttons["home-mode-challenge"].tap()
        app.buttons["home-challenge"].tap()
        XCTAssertFalse(app.buttons["challenge-theme-3"].exists)

        app.terminate()
        // Test the normal backfill path with three already completed base themes.
        app.launchArguments = ["-tutorialFinishedV1", "YES", "-challengeProgressV1", "2730"]
        app.launch()
        app.buttons["home-shop"].tap()
        XCTAssertTrue(swap.isEnabled)
        let balance = app.descendants(matching: .any)["shop-balance"].firstMatch
        let before = balance.label
        swap.tap()
        app.alerts.firstMatch.buttons["구매"].tap()
        bomb.tap()
        app.alerts.firstMatch.buttons["구매"].tap()
        XCTAssertNotEqual(balance.label, before)
        tapScrolled(app.buttons["shop-product-cat"], in: app)
        app.alerts.firstMatch.buttons["구매"].tap()
        XCTAssertFalse(app.buttons["shop-product-secretTheme"].exists)
        let savedBalance = balance.label
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Shop after theme purchase"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        app.terminate()

        app.launchArguments = ["-tutorialFinishedV1", "YES"]
        app.launch()
        app.buttons["home-shop"].tap()
        XCTAssertEqual(balance.label, savedBalance)
        app.buttons["shop-close"].tap()
        app.buttons["start"].tap()
        XCTAssertFalse(app.buttons["gameplay-item-swap"].exists)
        XCTAssertFalse(app.buttons["gameplay-item-bomb"].exists)
        let classicLevel = app.descendants(matching: .any)["hud-level"].firstMatch
        XCTAssertFalse(classicLevel.label.contains("다음 레벨까지"))
        app.terminate()
        app.launch()
        app.buttons["home-mode-arcade"].tap()
        app.buttons["startMix"].tap()
        let swapItem = app.buttons["gameplay-item-swap"]
        let bombItem = app.buttons["gameplay-item-bomb"]
        XCTAssertEqual(swapItem.value as? String, "1개")
        swapItem.tap()
        XCTAssertEqual(swapItem.value as? String, "0개")
        XCTAssertFalse(swapItem.isEnabled)
        XCTAssertFalse(bombItem.isEnabled, "Empty-board bomb must stay disabled")
        XCTAssertEqual(bombItem.value as? String, "1개")
        let pad = app.descendants(matching: .any)["arcade-touch-pad"].firstMatch
        let start = pad.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.18))
        start.press(forDuration: 0.005, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 55)),
                    withVelocity: .fast, thenHoldForDuration: 0)
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == YES"), object: bombItem)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed, "Bomb needs a settled block")
        if bombItem.isEnabled { bombItem.tap() }
        XCTAssertEqual(bombItem.value as? String, "0개", "A valid bomb consumes just one item")
        app.terminate()
        app.launch()

        app.buttons["home-mode-challenge"].tap()
        app.buttons["home-challenge"].tap()
        XCTAssertFalse(app.buttons["challenge-theme-3"].exists)
        tapScrolled(app.buttons["challenge-theme-0"], in: app)
        let first = app.buttons["challenge-stage-0"]
        XCTAssertTrue(first.isEnabled)
        first.tap()
        XCTAssertTrue(app.staticTexts["challenge-current-stage"].label.contains("항구"))
        XCTAssertFalse(app.buttons["gameplay-item-bomb"].exists)
        XCTAssertFalse(app.buttons["gameplay-item-swap"].exists)
        let end = XCTAttachment(screenshot: app.screenshot())
        end.name = "Harbor stage one"
        end.lifetime = .keepAlways
        add(end)
    }
}
