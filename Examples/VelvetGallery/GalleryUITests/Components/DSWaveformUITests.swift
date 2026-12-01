import XCTest

/// DSWaveform on its stage: a 0:42 voice message starting at 0:00, one
/// adjustable element "Voice message" whose value reads "0:21 of 0:42". A touch
/// maps straight across the waveform's width, so a tap at the middle is 0:21 on
/// any screen size (a point is about 0.15 s, well inside the rounding to a
/// second). The VoiceOver step is pinned in `DSWaveformTests`: XCUIElement has
/// no `increment()` / `decrement()` on iOS.
final class DSWaveformUITests: XCTestCase {
    @MainActor
    func testTapAndScrubMoveThePlayheadAndHoldAtTheEnds() {
        let app = StageLauncher.launch("DSWaveform")
        let waveform = app.element("Voice message")
        XCTAssertTrue(waveform.waitForExistence(timeout: 5))
        XCTAssertEqual(waveform.stringValue, "0:00 of 0:42")

        func point(_ fraction: CGFloat) -> XCUICoordinate {
            waveform.coordinate(withNormalizedOffset: CGVector(dx: fraction, dy: 0.5))
        }

        // A tap jumps there.
        point(0.5).tap()
        XCTAssertTrue(waveform.waitForValue("0:21 of 0:42"), "Got \(waveform.stringValue ?? "nil")")

        // A scrub from there back to a sixth: 0:07.
        point(0.5).press(forDuration: 0.1, thenDragTo: point(1.0 / 6.0), withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(waveform.waitForValue("0:07 of 0:42"), "Got \(waveform.stringValue ?? "nil")")

        // On past the end: it holds at the end.
        point(0.5).press(forDuration: 0.1, thenDragTo: point(1.1), withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(waveform.waitForValue("0:42 of 0:42"), "Got \(waveform.stringValue ?? "nil")")

        StageLauncher.attachScreenshot(app, named: "DSWaveform · 0:42", to: self)

        // A tap from the end jumps back: two thirds is 0:28.
        point(2.0 / 3.0).tap()
        XCTAssertTrue(waveform.waitForValue("0:28 of 0:42"), "Got \(waveform.stringValue ?? "nil")")

        // And past the start: it holds at the start.
        point(0.5).press(forDuration: 0.1, thenDragTo: point(-0.1), withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(waveform.waitForValue("0:00 of 0:42"), "Got \(waveform.stringValue ?? "nil")")
    }
}
