import XCTest

/// DSBreakdownBar on its stage: 100 GB of storage, Photos 45, Apps 25,
/// System 10 and 20 free, nothing selected. The bar is one accessibility
/// element, "Storage", whose value is a summary until a part is picked, then
/// that part ("Apps, 25%"). The read-out under it, "Selected part", holds the
/// selected label or "none". The test taps the bar the way a person would and
/// reads both back.
final class DSBreakdownBarUITests: XCTestCase {
    private let summary = "Photos 45%, Apps 25%, System 10%, 20% free"

    @MainActor
    func testTappingAPartSelectsItAndTappingAgainOrTheFreeSpaceClearsIt() {
        let app = StageLauncher.launch("DSBreakdownBar")
        let bar = app.element("Storage")
        let selected = app.element("Selected part")
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        XCTAssertTrue(selected.waitForExistence(timeout: 5))
        StageLauncher.settle()

        // Nothing selected: the bar reads every part and the free space.
        XCTAssertEqual(selected.stringValue, "none")
        XCTAssertEqual(bar.stringValue, summary)

        // Photos spans the first 45% of the bar.
        point(bar, at: 0.2).tap()
        XCTAssertTrue(selected.waitForValue("Photos"), "Got \(selected.stringValue ?? "nil")")
        XCTAssertTrue(bar.waitForValue("Photos, 45%"), "Got \(bar.stringValue ?? "nil")")

        // Apps is 45–70%: a tap there moves the selection.
        StageLauncher.settle(0.5)
        point(bar, at: 0.58).tap()
        XCTAssertTrue(selected.waitForValue("Apps"), "Got \(selected.stringValue ?? "nil")")
        XCTAssertTrue(bar.waitForValue("Apps, 25%"), "Got \(bar.stringValue ?? "nil")")

        // Tapping the selected part again clears it.
        StageLauncher.settle(0.5)
        point(bar, at: 0.58).tap()
        XCTAssertTrue(selected.waitForValue("none"), "A second tap should clear the selection. Got \(selected.stringValue ?? "nil")")
        XCTAssertTrue(bar.waitForValue(summary), "Got \(bar.stringValue ?? "nil")")

        // System is 70–80%; the free space after it clears the selection.
        StageLauncher.settle(0.5)
        point(bar, at: 0.75).tap()
        XCTAssertTrue(selected.waitForValue("System"), "Got \(selected.stringValue ?? "nil")")
        StageLauncher.attachScreenshot(app, named: "DSBreakdownBar · a part selected", to: self)

        StageLauncher.settle(0.5)
        point(bar, at: 0.92).tap()
        XCTAssertTrue(selected.waitForValue("none"), "A tap on the free space should clear the selection. Got \(selected.stringValue ?? "nil")")
    }

    /// A point `fraction` of the way across the bar. The bar is the top row of
    /// the element (the legend sits under it), 20 pt tall: aim 10 pt down.
    @MainActor
    private func point(_ bar: XCUIElement, at fraction: CGFloat) -> XCUICoordinate {
        bar.coordinate(withNormalizedOffset: CGVector(dx: fraction, dy: 0))
            .withOffset(CGVector(dx: 0, dy: 10))
    }
}
