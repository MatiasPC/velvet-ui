import XCTest

/// DSRulerPicker on its stage: a height ruler, 120–220 cm in whole centimetres,
/// starting at 170, one adjustable element "Height". Notches are 10 pt apart and
/// dragging left brings higher values under the needle, so a slow drag of
/// 100 pt moves the value by 10 on any screen size. Each drag rests at the
/// end before lifting, which the ruler treats as "no flick", so the value is
/// exactly where the finger left the tape.
final class DSRulerPickerUITests: XCTestCase {
    @MainActor
    func testDraggingTheTapeMovesTheValueAndHoldsAtTheEnds() {
        let app = StageLauncher.launch("DSRulerPicker")
        let ruler = app.element("Height")
        XCTAssertTrue(ruler.waitForExistence(timeout: 5))
        XCTAssertEqual(ruler.stringValue, "170")

        let center = ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        /// Presses the middle of the ruler and slowly drags it `dx` points across.
        func drag(_ dx: CGFloat) {
            center.press(
                forDuration: 0.1,
                thenDragTo: center.withOffset(CGVector(dx: dx, dy: 0)),
                withVelocity: .slow,
                thenHoldForDuration: 0.3
            )
        }

        // Left: higher values slide under the needle.
        drag(-100)
        XCTAssertTrue(ruler.waitForValue("180"), "Got \(ruler.stringValue ?? "nil")")

        // Right: lower values.
        drag(150)
        XCTAssertTrue(ruler.waitForValue("165"), "Got \(ruler.stringValue ?? "nil")")

        StageLauncher.attachScreenshot(app, named: "DSRulerPicker · 165", to: self)

        // Far past the low end: the tape stops at the minimum, never beyond it.
        drag(-150)
        XCTAssertTrue(ruler.waitForValue("180"), "Got \(ruler.stringValue ?? "nil")")
        // Three edge-to-edge drags, ~85% of the width each: well past 60 notches.
        let nearLeading = ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5))
        let nearTrailing = ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        for _ in 0..<3 {
            nearLeading.press(forDuration: 0.1, thenDragTo: nearTrailing,
                              withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        XCTAssertTrue(ruler.waitForValue("120"), "Got \(ruler.stringValue ?? "nil")")

        // And it moves on again from there.
        drag(-50)
        XCTAssertTrue(ruler.waitForValue("125"), "Got \(ruler.stringValue ?? "nil")")
    }
}
