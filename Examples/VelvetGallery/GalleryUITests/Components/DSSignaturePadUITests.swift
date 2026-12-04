import XCTest

/// DSSignaturePad on its stage: a delivery card with the pad (one element,
/// "Signature", value "Empty" / "Signed"), a stroke count read-out
/// ("signature.strokes") and an Accept button that unlocks after 40 pt of ink.
/// Each drag is one stroke; a tap is a dot, which signs the pad but leaves no
/// ink length, so Accept stays locked.
final class DSSignaturePadUITests: XCTestCase {
    @MainActor
    func testSignClearAndATapIsNotEnough() {
        let app = StageLauncher.launch("DSSignaturePad")
        let pad = app.element("Signature")
        XCTAssertTrue(pad.waitForExistence(timeout: 5))
        XCTAssertEqual(pad.stringValue, "Empty")

        let strokes = app.element("signature.strokes")
        let accept = app.buttons["Accept"]
        XCTAssertTrue(accept.waitForExistence(timeout: 5))
        XCTAssertFalse(accept.isEnabled, "Nothing signed yet.")
        XCTAssertFalse(app.buttons["Clear signature"].exists, "No Clear button on an empty pad.")

        func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
            pad.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
        }

        // One stroke across the pad.
        point(0.15, 0.45).press(forDuration: 0.05, thenDragTo: point(0.8, 0.6), withVelocity: .default, thenHoldForDuration: 0.05)
        XCTAssertTrue(pad.waitForValue("Signed"), "Got \(pad.stringValue ?? "nil")")
        XCTAssertTrue(waitForLabel(strokes, "1 stroke"), "Got \(strokes.label)")
        XCTAssertTrue(waitForEnabled(accept, true), "A real stroke unlocks Accept.")

        // A second one adds to it.
        point(0.2, 0.7).press(forDuration: 0.05, thenDragTo: point(0.6, 0.35), withVelocity: .default, thenHoldForDuration: 0.05)
        XCTAssertTrue(waitForLabel(strokes, "2 strokes"), "Got \(strokes.label)")

        StageLauncher.attachScreenshot(app, named: "DSSignaturePad · signed", to: self)

        // Clear wipes it.
        let clear = app.buttons["Clear signature"]
        XCTAssertTrue(clear.waitForExistence(timeout: 5))
        clear.tap()
        XCTAssertTrue(pad.waitForValue("Empty"), "Got \(pad.stringValue ?? "nil")")
        XCTAssertTrue(waitForLabel(strokes, "0 strokes"), "Got \(strokes.label)")
        XCTAssertTrue(waitForEnabled(accept, false))

        // A tap leaves a dot: signed, but no ink length, so Accept stays locked.
        point(0.5, 0.5).tap()
        XCTAssertTrue(pad.waitForValue("Signed"), "Got \(pad.stringValue ?? "nil")")
        XCTAssertTrue(waitForLabel(strokes, "1 stroke"), "Got \(strokes.label)")
        XCTAssertFalse(accept.isEnabled, "A stray tap isn't a signature.")
    }

    private func waitForLabel(_ element: XCUIElement, _ expected: String, timeout: TimeInterval = 15) -> Bool {
        let predicate = NSPredicate(format: "label == %@", expected)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    private func waitForEnabled(_ element: XCUIElement, _ expected: Bool, timeout: TimeInterval = 15) -> Bool {
        let predicate = NSPredicate(format: "isEnabled == %@", NSNumber(value: expected))
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
