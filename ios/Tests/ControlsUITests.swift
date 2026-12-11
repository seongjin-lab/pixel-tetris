import XCTest
import UIKit

final class ControlsUI: XCTestCase {
#if PIXEL_PERSONAL_TEST_WALLET
    func testPersonalBetaCoinsAreGrantedOnlyOnceOnLaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES", "-lastPlayedHomeModeV1", "classic"]
        app.launch()
        let balance = app.descendants(matching: .any)["home-coins"].firstMatch
        XCTAssertTrue(balance.waitForExistence(timeout: 6))
        let credited = balance.label
        XCTAssertTrue(credited.contains("300"))
        app.terminate()
        app.launch()
        XCTAssertEqual(balance.label, credited)
    }
#endif


    func testPurchaseConfirmationAndChapterThemes() {
        let app = XCUIApplication()
        // Completed Harbor and Snow; Desert only at 9/10; old hidden progress must stay hidden.
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES", "-lastPlayedHomeModeV1", "classic",
                               "-challengeProgressV1", "43674"]
        app.launch()
        let shop = app.buttons["home-shop"]
        XCTAssertTrue(shop.waitForExistence(timeout: 7))
        shop.tap()
        let swap = app.buttons["shop-product-swap"]
        let balance = app.descendants(matching: .any)["shop-balance"].firstMatch
        XCTAssertTrue(balance.exists)
        let before = balance.label
        swap.tap()
        let confirm = app.alerts.firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 3), "Spending coins must ask first")
        guard confirm.exists else { return }
        XCTAssertEqual(balance.label, before)
        confirm.buttons["취소"].tap()
        XCTAssertEqual(balance.label, before)
        swap.tap()
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        confirm.buttons["구매"].tap()
        func coins(_ label: String) -> Int { Int(label.filter { $0.isNumber }) ?? -1 }
        XCTAssertEqual(coins(balance.label), coins(before) - 4)
        XCTAssertFalse(app.buttons["shop-product-secretTheme"].exists)
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "Shop purchase confirmed once"; shot.lifetime = .keepAlways; add(shot)
        app.scrollViews.firstMatch.swipeUp()
        XCTAssertTrue(app.buttons["shop-close"].exists)
        app.scrollViews.firstMatch.swipeLeft()
        XCTAssertTrue(shop.waitForExistence(timeout: 4))
        app.buttons["home-profile"].tap()
        let harbor = app.buttons["profile-equip-chapter-0"]
        for _ in 0..<3 where !harbor.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(harbor.waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["profile-equip-chapter-2"].exists)
        XCTAssertFalse(app.buttons["profile-equip-chapter-1"].exists)
        XCTAssertFalse(app.buttons["profile-equip-secretTheme"].exists)
        harbor.tap()
        XCTAssertTrue(harbor.isSelected)
        XCTAssertFalse(confirm.exists, "Owned chapter theme must equip for free")
        let profile = XCTAttachment(screenshot: app.screenshot()); profile.name = "Earned chapter themes in Profile"; profile.lifetime = .keepAlways; add(profile)
        app.scrollViews.firstMatch.swipeLeft()
        XCTAssertTrue(shop.waitForExistence(timeout: 4))
        app.buttons["home-mode-challenge"].tap()
        app.buttons["home-challenge"].tap()
        XCTAssertTrue(app.buttons["challenge-theme-0"].exists)
        XCTAssertTrue(app.buttons["challenge-theme-2"].exists)
        XCTAssertFalse(app.buttons["challenge-theme-3"].exists)
    }

    func testProfileBrickShopAndHomeLayout() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES", "-lastPlayedHomeModeV1", "versus"]
        app.launch()
        let help = app.buttons["home-help"]
        XCTAssertTrue(help.waitForExistence(timeout: 7))
        XCTAssertLessThan(help.frame.minX, 32)
        let logo = app.descendants(matching: .any)["home-logo"].firstMatch
        XCTAssertGreaterThan(logo.frame.width, app.frame.width * 0.80)
        XCTAssertTrue(app.buttons["home-versus"].waitForExistence(timeout: 4))
        let preview = XCTAttachment(screenshot: app.screenshot()); preview.name = "Centered versus boards and larger wordmark"; preview.lifetime = .keepAlways; add(preview)

        app.buttons["home-shop"].tap()
        let brick = app.buttons["shop-product-brickTheme"]
        for _ in 0..<6 where !brick.isHittable { app.swipeUp() }
        XCTAssertTrue(brick.isHittable)
        XCTAssertTrue(brick.label.contains("45"))
        brick.tap()
        app.alerts.firstMatch.buttons["구매"].tap()
        XCTAssertFalse(brick.label.contains("45"))
        app.buttons["shop-close"].tap()
        app.buttons["home-profile"].tap()
        let close = app.buttons["profile-close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["게임 통계"].exists)
        let brickOwned = app.buttons["profile-equip-brickTheme"]
        for _ in 0..<3 where !brickOwned.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(brickOwned.exists)
        XCTAssertTrue(brickOwned.isSelected)
        app.buttons["profile-equip-standard"].tap()
        XCTAssertFalse(brickOwned.isSelected)
        brickOwned.tap()
        XCTAssertTrue(brickOwned.isSelected)
        let profile = XCTAttachment(screenshot: app.screenshot()); profile.name = "Profile stats and purchased Brick theme"; profile.lifetime = .keepAlways; add(profile)
        close.tap()

        app.buttons["home-mode-classic"].tap()
        let start = app.buttons["start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        let resume = app.buttons["resume"]
        (resume.exists ? resume : start).tap()
        XCTAssertTrue(app.descendants(matching: .any)["gameplay-coin-balance"].firstMatch.waitForExistence(timeout: 5))
    }

    func testFirstLaunchTutorialContinuesSameClassicRun() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-lastPlayedHomeModeV1", "classic"]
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
        let score = app.descendants(matching: .any)["hud-점수"].firstMatch
        let level = app.descendants(matching: .any)["hud-level"].firstMatch
        XCTAssertEqual(score.label, "점수 1", "A drop and one completed row must award exactly one point")
        XCTAssertFalse(level.label.contains("다음 레벨까지"))
        let settings = app.buttons["hud-settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 6))
        XCTAssertFalse(step.exists)
        XCTAssertFalse(app.buttons["start"].exists, "The game must not go back to the main menu")

        let openPadCenter = pad.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
        openPadCenter.press(forDuration: 0.005, thenDragTo: openPadCenter.withOffset(CGVector(dx: 0, dy: 66)),
                            withVelocity: .fast, thenHoldForDuration: 0)
        XCTAssertEqual(score.label, "점수 1", "A drop without a line clear must not change the score")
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
            app.launchArguments = ["-AppleLanguages", "(\(language))", "-tutorialFinishedV1", "YES", "-lastPlayedHomeModeV1", "classic"]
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

    func testNewGamePromptsForClassicAndArcadeAndCancelDoesNotOverwrite() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES", "-lastPlayedHomeModeV1", "classic"]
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

        func lowerBoard() throws -> Data {
            let board = app.descendants(matching: .any)["arcade-board"].firstMatch
            let shot = try XCTUnwrap(board.screenshot().image.cgImage)
            let top = shot.height * 3 / 5
            let settled = try XCTUnwrap(shot.cropping(to: CGRect(x: 0, y: top, width: shot.width, height: shot.height - top)))
            return try XCTUnwrap(UIImage(cgImage: settled).pngData())
        }

        for (startID, resumeID, mode) in [("start", "resume", "클래식"), ("startMix", "resumeMix", "아케이드")] {
            app.buttons[startID == "start" ? "home-mode-classic" : "home-mode-arcade"].tap()
            let resume = app.buttons[resumeID], start = app.buttons[startID]
            let confirm = app.buttons["new-run-confirm"]
            tapHome(resume.exists ? resume : start)
            XCTAssertFalse(confirm.exists, "A fresh start and Resume should never be intercepted")
            let score = app.descendants(matching: .any)["hud-점수"].firstMatch
            let pad = app.descendants(matching: .any)["arcade-touch-pad"].firstMatch
            let beforeDrop = try lowerBoard()
            let point = pad.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.18))
            point.press(forDuration: 0.005, thenDragTo: point.withOffset(CGVector(dx: 0, dy: 66)),
                        withVelocity: .fast, thenHoldForDuration: 0)
            RunLoop.current.run(until: Date().addingTimeInterval(0.8))
            let savedBoard = try lowerBoard()
            XCTAssertNotEqual(savedBoard, beforeDrop, "The drop must change the bottom of the board")
            let saved = score.label
            menu()

            tapHome(start)
            XCTAssertTrue(confirm.waitForExistence(timeout: 4))
            XCTAssertTrue(app.staticTexts["new-run-message"].label.contains(mode))
            app.buttons["new-run-cancel"].tap()
            tapHome(resume)
            XCTAssertEqual(score.label, saved)
            XCTAssertEqual(try lowerBoard(), savedBoard, "Canceling a new game must preserve the existing board")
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


    func testBrickGameTopOutKeepsFinalBoardBehindPopup() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES",
                               "-lastPlayedHomeModeV1", "classic", "-brickLCDThemeV1", "YES"]
        app.launch()
        let start = app.buttons["start"]
        let resume = app.buttons["resume"]
        XCTAssertTrue(start.waitForExistence(timeout: 6))
        (resume.exists ? resume : start).tap()
        let pad = app.descendants(matching: .any)["arcade-touch-pad"].firstMatch
        XCTAssertTrue(pad.waitForExistence(timeout: 5))
        let padFrame = pad.frame
        let appFrame = app.frame
        let point = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
            .withOffset(CGVector(dx: padFrame.midX - appFrame.minX, dy: padFrame.minY - appFrame.minY + 10))
        let end = app.buttons["game-over-menu"]
        for _ in 0..<25 {
            if end.exists { break }
            point.press(forDuration: 0.01, thenDragTo: point.withOffset(CGVector(dx: 0, dy: 68)),
                        withVelocity: .fast, thenHoldForDuration: 0)
            RunLoop.current.run(until: Date().addingTimeInterval(0.22))
        }
        XCTAssertTrue(end.waitForExistence(timeout: 5))
        let popup = app.descendants(matching: .any)["game-over-popup"].firstMatch
        XCTAssertTrue(popup.exists)
        let popupImage = popup.screenshot().image
        if let cg = popupImage.cgImage {
            var pixels = [UInt8](repeating: 0, count: 32 * 32 * 4)
            let purple = pixels.withUnsafeMutableBytes { bytes -> Int in
                guard let ctx = CGContext(data: bytes.baseAddress, width: 32, height: 32,
                                          bitsPerComponent: 8, bytesPerRow: 128,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return -1 }
                ctx.draw(cg, in: CGRect(x: 0, y: 0, width: 32, height: 32))
                return stride(from: 0, to: bytes.count, by: 4).filter {
                    let r = Int(bytes[$0]), g = Int(bytes[$0+1]), b = Int(bytes[$0+2])
                    return r > g + 9 && b > r + 4 && b > g + 12
                }.count
            }
            XCTAssertGreaterThanOrEqual(purple, 0)
            XCTAssertLessThan(purple, 60, "Brick Game panels must not use the standard purple palette")
        } else {
            XCTFail("Could not sample the game-over popup")
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Brick Game top-out piece behind results"
        shot.lifetime = .keepAlways
        add(shot)
        end.tap()
    }

    func testGameTouchAreaShowsBackgroundWithoutInstructionInk() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES",
                               "-lastPlayedHomeModeV1", "classic", "-brickLCDThemeV1", "NO"]
        app.launch()
        let start = app.buttons["start"]
        XCTAssertTrue(start.waitForExistence(timeout: 6))
        let resume = app.buttons["resume"]
        (resume.exists ? resume : start).tap()
        let pad = app.descendants(matching: .any)["arcade-touch-pad"].firstMatch
        XCTAssertTrue(pad.waitForExistence(timeout: 5))
        let board = app.descendants(matching: .any)["arcade-board"].firstMatch
        XCTAssertGreaterThan(pad.frame.height, 100)
        XCTAssertGreaterThanOrEqual(pad.frame.minY, board.frame.maxY)

        let image = try XCTUnwrap(pad.screenshot().image.cgImage)
        let crop = try XCTUnwrap(image.cropping(to: CGRect(x: image.width / 6, y: image.height / 4,
                                                         width: image.width * 2 / 3, height: image.height / 2)))
        var rgba = [UInt8](repeating: 0, count: crop.width * crop.height * 4)
        let inkPixels = try rgba.withUnsafeMutableBytes { bytes -> Int in
            let context = try XCTUnwrap(CGContext(data: bytes.baseAddress, width: crop.width, height: crop.height,
                                                 bitsPerComponent: 8, bytesPerRow: 4 * crop.width,
                                                 space: CGColorSpaceCreateDeviceRGB(),
                                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(crop, in: CGRect(x: 0, y: 0, width: crop.width, height: crop.height))
            return stride(from: 0, to: bytes.count, by: 4).filter {
                min(bytes[$0], bytes[$0 + 1], bytes[$0 + 2]) > 150
            }.count
        }
        XCTAssertLessThan(inkPixels, 180, "The touch area should not show the pale instruction lettering")

        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Touch area with artwork only"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testHomeRestoresLastPlayedModeNotLastBrowsedCard() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES"]
        app.launch()
        let arcade = app.buttons["home-mode-arcade"]
        XCTAssertTrue(arcade.waitForExistence(timeout: 6))
        arcade.tap()
        let resume = app.buttons["resumeMix"]
        let play = resume.exists ? resume : app.buttons["startMix"]
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        play.tap()
        let settings = app.buttons["hud-settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        app.buttons["settings-menu"].tap()

        app.buttons["home-mode-challenge"].tap()
        XCTAssertTrue(app.buttons["home-challenge"].waitForExistence(timeout: 5))
        app.buttons["home-challenge"].tap()
        // Merely visiting another mode or its stage picker does not count as play.
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["resumeMix"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["home-challenge"].exists)
        let title = app.staticTexts["home-mode-title-arcade"]
        XCTAssertTrue(title.exists)
        XCTAssertLessThan(title.frame.midY / app.frame.height, 0.77)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Expanded preview and raised mode title"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testHomeCarouselSwipesThroughFourModesAndKeepsSelection() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES", "-lastPlayedHomeModeV1", "classic"]
        app.launch()
        let classic = app.buttons["home-mode-classic"]
        XCTAssertTrue(classic.waitForExistence(timeout: 6))
        let start = app.buttons["start"]
        XCTAssertTrue(start.isHittable)
        XCTAssertEqual((app.buttons["resume"].exists ? app.buttons["resume"] : start).frame.midY / app.frame.height, 0.50, accuracy: 0.13)
        app.swipeRight()
        XCTAssertTrue(app.buttons["home-versus"].waitForExistence(timeout: 5))
        app.swipeLeft()
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        app.swipeLeft()
        XCTAssertTrue((app.buttons["resumeMix"].exists ? app.buttons["resumeMix"] : app.buttons["startMix"]).waitForExistence(timeout: 5))
        app.swipeLeft()
        XCTAssertTrue(app.buttons["home-challenge"].waitForExistence(timeout: 5))
        app.swipeLeft()
        XCTAssertTrue(app.buttons["home-versus"].waitForExistence(timeout: 5))
        app.swipeLeft()
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        app.swipeRight()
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

    func testProfileShowsGameCenterAndNoFinishedGameCount() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES", "-lastPlayedHomeModeV1", "classic"]
        app.launch()
        XCTAssertTrue(app.buttons["home-profile"].waitForExistence(timeout: 7))
        app.buttons["home-profile"].tap()
        XCTAssertTrue(app.staticTexts["Game Center"].exists)
        XCTAssertTrue(app.staticTexts["1:1 전적"].exists)
        XCTAssertFalse(app.staticTexts["종료한 게임"].exists)
        if app.staticTexts["연결 안 됨"].exists {
            XCTAssertTrue(app.buttons["profile-game-center-connect"].exists)
        } else {
            XCTAssertTrue(app.staticTexts["연결됨"].exists)
        }
    }

    func testHomePreviewCanBeOffAndStaysOffAfterRelaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES", "-lastPlayedHomeModeV1", "classic"]
        app.launch()
        let settings = app.buttons["home-settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 7))
        func sample() throws -> Data {
            let bitmap = try XCTUnwrap(app.screenshot().image.cgImage)
            let rect = CGRect(x: bitmap.width / 9, y: bitmap.height * 28 / 100, width: bitmap.width * 7 / 9, height: bitmap.height * 58 / 100)
            let slice = try XCTUnwrap(bitmap.cropping(to: rect))
            return try XCTUnwrap(UIImage(cgImage: slice).pngData())
        }
        settings.tap()
        let toggle = app.switches["settings-home-preview"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "Preview playback must have its own settings switch")
        guard toggle.exists else { return }
        func tapSwitch() {
            let x = max(0.50, 1 - 24 / max(1, toggle.frame.width))
            toggle.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5)).tap()
        }
        if toggle.value as? String == "1" { tapSwitch() }
        XCTAssertEqual(toggle.value as? String, "0")
        app.buttons["settings-close"].tap()
        for mode in ["classic", "arcade", "challenge", "versus"] {
            app.buttons["home-mode-" + mode].tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.35))
            let first = try sample()
            RunLoop.current.run(until: Date().addingTimeInterval(0.65))
            XCTAssertEqual(first, try sample(), mode + " thumbnail must stay still")
        }
        app.terminate()
        app.launch()
        settings.tap()
        XCTAssertEqual(toggle.value as? String, "0")
        tapSwitch()
        XCTAssertEqual(toggle.value as? String, "1")
        app.buttons["settings-close"].tap()
        app.buttons["home-mode-classic"].tap()
        let moving = try sample()
        RunLoop.current.run(until: Date().addingTimeInterval(1.1))
        XCTAssertNotEqual(moving, try sample(), "Playback must resume when enabled")
    }

    func testHomeBestRecordsUseReadableSizing() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES", "-lastPlayedHomeModeV1", "classic",
                               "-classicLineBestV1", "123456", "-arcadeLineBestV1", "1234567"]
        app.launch()
        for (mode, id, digits) in [("classic", "start-best", "123456"), ("arcade", "startMix-best", "1234567")] {
            if mode == "arcade" { app.buttons["home-mode-arcade"].tap() }
            let best = app.descendants(matching: .any)[id].firstMatch
            let title = app.staticTexts["home-mode-title-" + mode]
            XCTAssertTrue(best.waitForExistence(timeout: 7))
            XCTAssertTrue(title.exists)
            XCTAssertTrue(best.label.contains("최고 기록"))
            XCTAssertTrue(best.label.filter { $0.isNumber }.hasSuffix(digits))
            XCTAssertGreaterThan(best.frame.height, 41, "The record label and score should occupy at least two readable lines")
            XCTAssertGreaterThan(best.frame.minX, title.frame.maxX)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "Larger home best record - " + mode
            shot.lifetime = .keepAlways
            add(shot)
        }
    }

    func testHomeKeycapHasColoredLowerEdge() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES", "-lastPlayedHomeModeV1", "classic"]
        app.launch()
        let shop = app.buttons["home-shop"]
        XCTAssertTrue(shop.waitForExistence(timeout: 7))
        let bitmap = try XCTUnwrap(shop.screenshot().image.cgImage)
        func rgb(_ vertical: Double) throws -> [Int] {
            let point = CGRect(x: bitmap.width / 2, y: Int(Double(bitmap.height) * vertical), width: 1, height: 1)
            let sample = try XCTUnwrap(bitmap.cropping(to: point))
            var bytes = [UInt8](repeating: 0, count: 4)
            bytes.withUnsafeMutableBytes { buffer in
                let context = CGContext(data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                context?.draw(sample, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            }
            return bytes.map(Int.init)
        }
        let face = try rgb(0.19)
        let lowerEdge = try rgb(0.81)
        XCTAssertGreaterThan(lowerEdge[0] - face[0], 28, "Amber should stand out on the lower edge, not the key face")
        XCTAssertGreaterThan(lowerEdge[0] - lowerEdge[1], 12)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "2C low keycaps with book icon"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testHomeHeaderIconsAreEqualSizeAndOpenTheirScreens() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES", "-lastPlayedHomeModeV1", "classic"]
        app.launch()
        let shop = app.buttons["home-shop"]
        let help = app.buttons["home-help"]
        let settings = app.buttons["home-settings"]
        XCTAssertTrue(help.waitForExistence(timeout: 6))
        let profile = app.buttons["home-profile"]
        XCTAssertTrue(help.isHittable && shop.isHittable && settings.isHittable && profile.isHittable)
        let logo = app.descendants(matching: .any)["home-logo"].firstMatch
        XCTAssertTrue(logo.exists)
        XCTAssertEqual(logo.frame.width / logo.frame.height, 188.0 / 41.0, accuracy: 0.15)
        for item in [shop, help, profile, settings] {
            XCTAssertEqual(item.frame.width, 44, accuracy: 1)
            XCTAssertEqual(item.frame.height, 44, accuracy: 1)
            XCTAssertEqual(item.frame.midY, settings.frame.midY, accuracy: 1)
        }
        XCTAssertLessThan(help.frame.midX, app.frame.midX)
        XCTAssertLessThan(help.frame.midX, settings.frame.midX)
        XCTAssertEqual(shop.label, "상점")
        let copyright = app.staticTexts["home-copyright"]
        let version = app.staticTexts["home-version"]
        XCTAssertEqual(copyright.label, "© 2026 seongjin-lab")
        XCTAssertTrue(version.label.hasPrefix("v") && version.label.contains("("))
        XCTAssertLessThan(copyright.frame.midX, app.frame.midX)
        XCTAssertGreaterThan(version.frame.midX, app.frame.midX)
        XCTAssertGreaterThan(version.frame.minY, app.frame.height * 0.80)
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "Matching home menu icons"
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
        XCTAssertFalse(app.buttons["theme-standard"].exists)
        XCTAssertFalse(app.buttons["theme-brick"].exists)
    }

    func testLegacyKeypadPreferenceNoLongerChangesTouchControls() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-tutorialFinishedV1", "YES", "-joystickControls", "YES", "-lastPlayedHomeModeV1", "classic"]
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
