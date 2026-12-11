import XCTest

final class AudioSettingsUI: XCTestCase {
    func testSeparateAudioAndHapticPreferencesPersist() {
        let app = XCUIApplication()
        app.launchArguments = ["-tutorialFinishedV1", "YES"]
        app.launch()
        app.buttons["home-settings"].tap()
        let music = app.sliders["settings-music-volume"]
        let effects = app.sliders["settings-effects-volume"]
        let haptics = app.switches["settings-haptics"]
        XCTAssertTrue(music.waitForExistence(timeout: 8))
        XCTAssertTrue(effects.exists)
        XCTAssertTrue(haptics.exists)
        let effectsOriginal = effects.value as? String
        let musicOriginal = music.value as? String
        music.adjust(toNormalizedSliderPosition: 0)
        XCTAssertEqual(effects.value as? String, effectsOriginal)
        let musicValue = music.value as? String
        XCTAssertNotEqual(musicValue, musicOriginal)
        effects.adjust(toNormalizedSliderPosition: 0.40)
        XCTAssertEqual(music.value as? String, musicValue)
        XCTAssertNotEqual(effects.value as? String, effectsOriginal)
        let effectsValue = effects.value as? String
        let hapticsOriginal = haptics.value as? String
        // SwiftUI exposes the whole labelled row as the accessibility frame.
        // Tap the native trailing switch instead of the row's empty center.
        let switchX = max(0.50, 1 - 24 / max(1, haptics.frame.width))
        haptics.coordinate(withNormalizedOffset: CGVector(dx: switchX, dy: 0.5)).tap()
        let hapticsValue = haptics.value as? String
        XCTAssertNotEqual(hapticsValue, hapticsOriginal)
        app.buttons["settings-close"].tap()
        app.terminate()
        app.launch()
        app.buttons["home-settings"].tap()
        XCTAssertEqual(music.value as? String, musicValue)
        XCTAssertEqual(effects.value as? String, effectsValue)
        XCTAssertEqual(haptics.value as? String, hapticsValue)
    }
}
