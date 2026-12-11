import XCTest

final class ControlsUI: XCTestCase {
    func testVisualBrickThemeCanBeEnabledAndSwitchedWithoutResettingGame() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES"]
        app.launch()
        app.buttons["home-settings"].tap()
        let tone = app.buttons["theme-brick"]
        XCTAssertTrue(tone.waitForExistence(timeout: 5))
        tone.tap()
        app.buttons["settings-close"].tap()

        let resume = app.buttons["resume"]
        (resume.exists ? resume : app.buttons["start"]).tap()
        let lcd = app.staticTexts["brick-lcd-case"]
        XCTAssertTrue(lcd.waitForExistence(timeout: 6))
        let snapshot = XCTAttachment(screenshot: app.screenshot())
        snapshot.name = "Brick Game LCD"
        snapshot.lifetime = .keepAlways
        add(snapshot)
        let score = app.descendants(matching: .any)["hud-점수"].firstMatch
        let before = score.label
        app.buttons["hud-settings"].tap()
        app.buttons["theme-standard"].tap()
        app.buttons["settings-close"].tap()
        XCTAssertFalse(lcd.exists)
        XCTAssertEqual(score.label, before)
        app.buttons["hud-settings"].tap()
        app.buttons["settings-menu"].tap()
        XCTAssertTrue(app.buttons["resume"].exists)
    }

    func testFirstLaunchTutorialContinuesSameClassicRun() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)"]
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
        help.tap()
        app.buttons["help-tutorial"].tap()
        XCTAssertEqual(step.label, "오른쪽으로 한 칸")
        app.buttons["tutorial-skip-lesson"].tap()
        settings.tap()
        app.buttons["settings-menu"].tap()
        XCTAssertTrue(app.buttons["resume"].waitForExistence(timeout: 5))
    }

    func testLocalizationTracksPreferredLanguageAndFallsBackToEnglish() {
        let app = XCUIApplication()
        let cases = [
            ("ko", "상점", "게임 방법", "환경설정"),
            ("en", "Shop", "How to Play", "Settings"),
            ("ja", "ショップ", "遊び方", "設定"),
            ("zh-Hans", "商店", "玩法", "设置"),
            ("zh-Hant", "商店", "玩法", "設定"),
            ("fr", "Shop", "How to Play", "Settings")
        ]
        for (language, shopTitle, helpTitle, settingsTitle) in cases {
            app.launchArguments = ["-AppleLanguages", "(\(language))", "-tutorialFinishedV1", "YES"]
            app.launch()
            let shop = app.buttons["home-shop"]
            let help = app.buttons["home-help"]
            let settings = app.buttons["home-settings"]
            XCTAssertTrue(shop.waitForExistence(timeout: 5), language)
            XCTAssertEqual(shop.label, shopTitle, language)
            XCTAssertEqual(help.label, helpTitle, language)
            XCTAssertEqual(settings.label, settingsTitle, language)
            XCTAssertFalse(app.staticTexts["01 / 04"].exists)
            XCTAssertFalse(app.staticTexts["PIXEL ARCADE"].exists)
            settings.tap()
            XCTAssertEqual(app.staticTexts["settings-title"].label, settingsTitle, language)
            if language == "ja" || language == "zh-Hant" {
                let snap = XCTAttachment(screenshot: app.screenshot())
                snap.name = "Settings language \(language)"
                snap.lifetime = .keepAlways
                add(snap)
            }
            app.terminate()
        }
    }

    func testNewGamePromptsForClassicAndArcadeAndCancelDoesNotOverwrite() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES"]
        app.launch()
        let settings = app.buttons["hud-settings"]
        func menu() {
            settings.tap()
            app.buttons["settings-menu"].tap()
        }
        func tapHome(_ button: XCUIElement) {
            if !button.isHittable { app.scrollViews.firstMatch.swipeUp() }
            button.tap()
        }

        for (startID, resumeID, mode) in [("start", "resume", "클래식"), ("startMix", "resumeMix", "아케이드")] {
            app.buttons[startID == "start" ? "home-mode-classic" : "home-mode-arcade"].tap()
            let resume = app.buttons[resumeID], start = app.buttons[startID]
            let confirm = app.buttons["new-run-confirm"]
            tapHome(resume.exists ? resume : start)
            XCTAssertFalse(confirm.exists, "A fresh start and Resume should never be intercepted")
            let score = app.descendants(matching: .any)["hud-점수"].firstMatch
            let pad = app.descendants(matching: .any)["arcade-touch-pad"].firstMatch
            let point = pad.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.18))
            point.press(forDuration: 0.005, thenDragTo: point.withOffset(CGVector(dx: 0, dy: 66)),
                        withVelocity: .fast, thenHoldForDuration: 0)
            let earned = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", "점수 0"), object: score)
            XCTAssertEqual(XCTWaiter.wait(for: [earned], timeout: 4), .completed)
            let saved = score.label
            menu()

            tapHome(start)
            XCTAssertTrue(confirm.waitForExistence(timeout: 4))
            XCTAssertTrue(app.staticTexts["new-run-message"].label.contains(mode))
            app.buttons["new-run-cancel"].tap()
            tapHome(resume)
            XCTAssertEqual(score.label, saved)
            menu()

            tapHome(start)
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.08)).tap()
            XCTAssertFalse(confirm.exists)
            XCTAssertTrue(resume.exists)
            tapHome(start)
            confirm.tap()
            XCTAssertTrue(settings.waitForExistence(timeout: 5))
            XCTAssertEqual(score.label, "점수 0")
            menu()
        }
    }

    func testHomeCarouselSwipesThroughFourModesAndKeepsSelection() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES"]
        app.launch()
        let classic = app.buttons["home-mode-classic"]
        XCTAssertTrue(classic.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["start"].isHittable)
        app.swipeLeft()
        XCTAssertTrue((app.buttons["resumeMix"].exists ? app.buttons["resumeMix"] : app.buttons["startMix"]).waitForExistence(timeout: 5))
        app.swipeLeft()
        XCTAssertTrue(app.buttons["home-challenge"].waitForExistence(timeout: 5))
        app.swipeLeft()
        XCTAssertTrue(app.buttons["home-versus"].waitForExistence(timeout: 5))
        app.buttons["home-versus"].tap()
        app.buttons["versus-lobby-back"].tap()
        XCTAssertTrue(app.buttons["home-versus"].waitForExistence(timeout: 5))
        classic.tap()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 5))
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Classic carousel"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    func testHomeHeaderIconsAreEqualSizeAndOpenTheirScreens() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES"]
        app.launch()
        let shop = app.buttons["home-shop"]
        let help = app.buttons["home-help"]
        let settings = app.buttons["home-settings"]
        XCTAssertTrue(help.waitForExistence(timeout: 6))
        XCTAssertTrue(help.isHittable && shop.isHittable && settings.isHittable)
        let logo = app.descendants(matching: .any)["home-logo"].firstMatch
        XCTAssertTrue(logo.exists)
        XCTAssertEqual(logo.frame.width / logo.frame.height, 188.0 / 41.0, accuracy: 0.15)
        for item in [shop, help, settings] {
            XCTAssertEqual(item.frame.width, 44, accuracy: 1)
            XCTAssertEqual(item.frame.height, 44, accuracy: 1)
            XCTAssertEqual(item.frame.midY, settings.frame.midY, accuracy: 1)
        }
        XCTAssertGreaterThan(help.frame.midX, app.frame.midX)
        XCTAssertLessThan(help.frame.midX, settings.frame.midX)
        XCTAssertEqual(shop.label, "상점")
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "Matching top right menu icons"
        preview.lifetime = .keepAlways
        add(preview)

        help.tap()
        XCTAssertTrue(app.staticTexts["help-title"].exists)
        app.buttons["help-close"].tap()
        shop.tap()
        XCTAssertTrue(app.buttons["shop-close"].waitForExistence(timeout: 5))
        app.buttons["shop-close"].tap()
        settings.tap()
        XCTAssertTrue(app.staticTexts["settings-title"].exists)
    }

    func testLegacyKeypadPreferenceNoLongerChangesTouchControls() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES", "-joystickControls", "YES"]
        app.launch()
        let resume = app.buttons["resume"]
        (resume.exists ? resume : app.buttons["start"]).tap()
        XCTAssertTrue(app.descendants(matching: .any)["arcade-touch-pad"].firstMatch.exists)
        XCTAssertFalse(app.buttons["keypad-left"].exists)
        XCTAssertFalse(app.buttons["keypad-hard-drop"].exists)
        app.buttons["hud-settings"].tap()
        XCTAssertFalse(app.buttons["controls-keypad"].exists)
        XCTAssertTrue(app.switches["settings-haptics"].exists || app.descendants(matching: .any)["settings-haptics"].firstMatch.exists)
    }
}
