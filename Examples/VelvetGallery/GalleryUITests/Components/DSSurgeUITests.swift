import XCTest

/// DSSurge on its stage: three preset orbs ("rise", "fall", "charge") and a
/// `DSHoldToConfirm(surge: .charge)` labelled "Hold to begin". The haptic half
/// can't be observed on a simulator (no actuator); this pins the interaction:
/// the orbs are the tap targets, an early release never confirms, and a full
/// hold confirms once.
final class DSSurgeUITests: XCTestCase {
    @MainActor
    func testOrbsPlayAndOnlyAFullHoldConfirms() {
        let app = StageLauncher.launch("DSSurge")

        for name in ["rise", "fall", "charge"] {
            let orb = app.buttons[name]
            XCTAssertTrue(orb.waitForExistence(timeout: 5), "No \(name) orb")
            orb.tap()
        }
        StageLauncher.settle(1.2)
        StageLauncher.attachScreenshot(app, named: "DSSurge · presets playing", to: self)
        XCTAssertEqual(app.state, .runningForeground)

        let hold = app.element("Hold to begin")
        XCTAssertTrue(hold.waitForExistence(timeout: 5))

        // Let go early: the surge sinks back and nothing is confirmed.
        hold.press(forDuration: 0.5)
        StageLauncher.settle(1.0)
        XCTAssertNotEqual(hold.stringValue, "Let's go")

        // Hold past the 1.2s default: confirmed.
        hold.press(forDuration: 2.0)
        XCTAssertTrue(hold.waitForValue("Let's go"), "Got \(hold.stringValue ?? "nil")")
        StageLauncher.attachScreenshot(app, named: "DSSurge · hold confirmed", to: self)
    }
}
