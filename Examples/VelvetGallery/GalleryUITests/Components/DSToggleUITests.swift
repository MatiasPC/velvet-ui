import XCTest

/// DSToggle on its stage: a tap flips the VoiceOver value, a second tap flips
/// it back, and the small 26 pt switch also answers a tap just outside its
/// track, inside its 44 pt touch area.
final class DSToggleUITests: XCTestCase {
    @MainActor
    func testTapTogglesTheValue() {
        let app = StageLauncher.launch("DSToggle")
        let toggle = app.element("Push notifications")
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.stringValue, "Off")

        toggle.tap()
        XCTAssertTrue(toggle.waitForValue("On"), "Got \(toggle.stringValue ?? "nil")")

        toggle.tap()
        XCTAssertTrue(toggle.waitForValue("Off"), "Got \(toggle.stringValue ?? "nil")")
    }

    @MainActor
    func testSmallSwitchAnswersATapJustOutsideItsTrack() {
        let app = StageLauncher.launch("DSToggle")
        let toggle = app.element("toggle.compact")
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.stringValue, "Off")

        // The track is 26 pt tall, so 19 pt below its centre is 6 pt under the
        // track, inside the 9 pt of reach the 44 pt touch area adds. Below the
        // last row there is only the card's padding, so nothing else takes it.
        let centre = toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        centre.withOffset(CGVector(dx: 0, dy: 19)).tap()
        XCTAssertTrue(toggle.waitForValue("On"), "Got \(toggle.stringValue ?? "nil")")

        // A plain tap on the track still turns it back off.
        toggle.tap()
        XCTAssertTrue(toggle.waitForValue("Off"), "Got \(toggle.stringValue ?? "nil")")

        StageLauncher.attachScreenshot(app, named: "DSToggle · small switch", to: self)
    }
}
