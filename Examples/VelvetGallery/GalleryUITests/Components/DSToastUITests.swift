import XCTest

/// DSToast on its stage: a plain toast is announced as one element, and an
/// action toast's Undo runs its action and dismisses it, while a tap on the
/// message leaves it alone.
final class DSToastUITests: XCTestCase {
    @MainActor
    func testToastShowsAsOneLabelledElement() {
        let app = StageLauncher.launch("DSToast")
        let save = app.element("Save")
        XCTAssertTrue(save.waitForExistence(timeout: 5))

        save.tap()
        XCTAssertTrue(app.element("Success: Saved to your library").waitForExistence(timeout: 10))
    }

    @MainActor
    func testUndoRunsTheActionAndDismisses() {
        let app = StageLauncher.launch("DSToast")
        let photos = app.element("toast.photos")
        XCTAssertTrue(photos.waitForExistence(timeout: 5))
        XCTAssertEqual(photos.stringValue, "12")

        app.element("Delete photo").tap()
        // With a toast on screen one accessibility snapshot has taken over 10 s
        // on a loaded runner, so this wait gets room for two of them. The value
        // must still be exactly "11"; the toast is sticky, so nothing races it.
        XCTAssertTrue(photos.waitForValue("11", timeout: 30), "Got \(photos.stringValue ?? "nil")")

        let toast = app.element("Info: Photo deleted")
        XCTAssertTrue(toast.waitForExistence(timeout: 10))
        StageLauncher.settle()

        // A tap on the message is not a tap on Undo.
        toast.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).tap()
        XCTAssertEqual(photos.stringValue, "11", "A tap on the message ran the action.")

        // The banner is one VoiceOver element (Undo is its named action), so the
        // button is reached by position: the element spans the 20 pt screen
        // margin, then 16 pt of banner padding, then the ~48 pt "Undo" button.
        toast.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
            .withOffset(CGVector(dx: -60, dy: 0))
            .tap()
        XCTAssertTrue(photos.waitForValue("12", timeout: 30), "Got \(photos.stringValue ?? "nil")")

        // The action presented a confirmation, which replaced the action toast.
        XCTAssertTrue(app.element("Success: Photo restored").waitForExistence(timeout: 10))
        XCTAssertFalse(toast.exists, "The action toast stayed up after Undo.")

        StageLauncher.attachScreenshot(app, named: "DSToast · after Undo", to: self)
    }
}
