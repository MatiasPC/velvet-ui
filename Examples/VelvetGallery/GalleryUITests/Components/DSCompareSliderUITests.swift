import XCTest

/// DSCompareSlider on its stage: a photo filter comparison at an even split,
/// one adjustable element "Photo comparison" whose value reads "Before 50
/// percent, After 50 percent". A touch maps straight across the slider's width,
/// so a tap at a quarter is 25 percent on any screen size. The VoiceOver step
/// is pinned in `DSCompareSliderTests`: XCUIElement has no `increment()` /
/// `decrement()` on iOS.
final class DSCompareSliderUITests: XCTestCase {
    @MainActor
    func testTapAndSidewaysDragMoveTheHandleAndAVerticalDragDoesNot() {
        let app = StageLauncher.launch("DSCompareSlider")
        let slider = app.element("Photo comparison")
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        XCTAssertEqual(slider.stringValue, "Before 50 percent, After 50 percent")

        func point(_ x: CGFloat, _ y: CGFloat = 0.5) -> XCUICoordinate {
            slider.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
        }

        // A tap moves the handle there.
        point(0.25).tap()
        XCTAssertTrue(slider.waitForValue("Before 25 percent, After 75 percent"), "Got \(slider.stringValue ?? "nil")")

        // A mostly vertical drag belongs to scrolling: the handle stays.
        point(0.5, 0.2).press(forDuration: 0.1, thenDragTo: point(0.6, 0.9), withVelocity: .slow, thenHoldForDuration: 0.2)
        StageLauncher.settle()
        XCTAssertEqual(slider.stringValue, "Before 25 percent, After 75 percent")

        // A sideways drag follows the finger.
        point(0.25).press(forDuration: 0.1, thenDragTo: point(0.8), withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(slider.waitForValue("Before 80 percent, After 20 percent"), "Got \(slider.stringValue ?? "nil")")

        // On past the right edge: it holds at the end, all "before".
        point(0.8).press(forDuration: 0.1, thenDragTo: point(1.05), withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(slider.waitForValue("Before 100 percent, After 0 percent"), "Got \(slider.stringValue ?? "nil")")

        StageLauncher.attachScreenshot(app, named: "DSCompareSlider · all before", to: self)

        // And past the left edge: all "after".
        point(0.9).press(forDuration: 0.1, thenDragTo: point(-0.05), withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(slider.waitForValue("Before 0 percent, After 100 percent"), "Got \(slider.stringValue ?? "nil")")
    }
}
