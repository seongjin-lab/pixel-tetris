import XCTest

final class TrailShopUI: XCTestCase {
    func testTrailPurchaseAndReload() {
        let app = XCUIApplication()
        app.launchArguments = ["-tutorialFinishedV1", "YES", "-challengeProgressV1", "2730"]
        app.launch()
        app.buttons["home-shop"].tap()
        let balance = app.descendants(matching: .any)["shop-balance"].firstMatch
        let before = balance.label
        let scroll = app.scrollViews.firstMatch
        let mint = app.buttons["shop-product-trailMint"]
        let white = app.buttons["shop-product-trailWhite"]
        func reach(_ button: XCUIElement) {
            for _ in 0..<7 {
                if button.exists && button.isHittable { return }
                scroll.swipeUp()
            }
            XCTAssertTrue(button.isHittable)
        }
        reach(mint)
        XCTAssertTrue(white.label.contains("장착 중"))
        XCTAssertTrue(mint.label.contains("12코인"))
        mint.tap()
        app.alerts.firstMatch.buttons["구매"].tap()
        XCTAssertTrue(mint.label.contains("장착 중"))
        let paid = balance.label
        XCTAssertNotEqual(paid, before)
        white.tap()
        XCTAssertTrue(white.label.contains("장착 중"))
        XCTAssertTrue(mint.label.contains("장착"))
        mint.tap()
        XCTAssertEqual(balance.label, paid)
        app.terminate()
        app.launchArguments = ["-tutorialFinishedV1", "YES"]
        app.launch()
        app.buttons["home-shop"].tap()
        reach(mint)
        XCTAssertTrue(mint.label.contains("장착 중"))
        XCTAssertEqual(balance.label, paid)
    }
}
