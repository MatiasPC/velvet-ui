import XCTest

/// DSButton on its stage. "Pay $24.00" counts a payment and starts loading until
/// "Cancel order" stops it; the "Payments" read-out holds the count. The test
/// checks what VoiceOver reads while it loads, that it keeps its size and
/// ignores taps, and that buttons grow with Dynamic Type (they were fixed-size).
final class DSButtonUITests: XCTestCase {
    @MainActor
    func testLoadingKeepsTheTitleAndIgnoresTaps() {
        let app = StageLauncher.launch("DSButton")
        let pay = app.element("Pay $24.00")
        let payments = app.element("Payments")
        XCTAssertTrue(pay.waitForExistence(timeout: 5), "No button named \"Pay $24.00\".")
        XCTAssertTrue(payments.waitForValue("0"), "Got \(payments.stringValue ?? "nil")")
        XCTAssertTrue(pay.isEnabled)
        let restingSize = pay.frame.size

        pay.tap()
        XCTAssertTrue(payments.waitForValue("1"), "Got \(payments.stringValue ?? "nil")")
        XCTAssertTrue(pay.waitForValue("Loading"), "Got \(pay.stringValue ?? "nil")")
        XCTAssertTrue(waitUntil(pay, isEnabled: false), "A loading button should be disabled.")
        XCTAssertEqual(pay.frame.size, restingSize, "The button changed size while loading.")
        StageLauncher.attachScreenshot(app, named: "DSButton · loading", to: self)

        // A second tap while it loads must not run the action again.
        pay.tap()
        StageLauncher.settle()
        XCTAssertEqual(payments.stringValue, "1", "A loading button ran its action.")

        app.element("Cancel order").tap()
        XCTAssertTrue(waitUntil(pay, isEnabled: true), "The button stayed disabled after loading.")
        XCTAssertEqual(pay.stringValue ?? "", "", "The button still reads as loading.")

        pay.tap()
        XCTAssertTrue(payments.waitForValue("2"), "Got \(payments.stringValue ?? "nil")")
    }

    @MainActor
    func testButtonsGrowWithDynamicType() {
        let regular = sizes(extraArguments: [])
        let larger = sizes(extraArguments: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL",
        ])
        // The medium button's 44 pt is a minimum: a larger title must push past it.
        // (The large button's 52 pt can still hold a title at this size.)
        XCTAssertGreaterThan(larger.save.height, regular.save.height, "\"Save for later\" didn't grow (\(regular.save) → \(larger.save)).")
        XCTAssertGreaterThanOrEqual(larger.pay.height, regular.pay.height, "\"Pay\" shrank (\(regular.pay) → \(larger.pay)).")
        XCTAssertGreaterThan(larger.cancel.width, regular.cancel.width * 1.3, "The title didn't scale (\(regular.cancel) → \(larger.cancel)).")
    }

    /// Launches the stage and reads the size of the primary and the ghost button.
    @MainActor
    private func sizes(extraArguments: [String]) -> (pay: CGSize, save: CGSize, cancel: CGSize) {
        let app = StageLauncher.launch("DSButton", extraArguments: extraArguments)
        StageLauncher.settle()
        StageLauncher.attachScreenshot(app, named: "DSButton · \(extraArguments.last ?? "default size")", to: self)
        let pay = app.element("Pay $24.00")
        let save = app.element("Save for later")
        let cancel = app.element("Cancel order")
        XCTAssertTrue(pay.waitForExistence(timeout: 5), "No button named \"Pay $24.00\".")
        XCTAssertTrue(save.waitForExistence(timeout: 5), "No button named \"Save for later\".")
        XCTAssertTrue(cancel.waitForExistence(timeout: 5), "No button named \"Cancel order\".")
        return (pay.frame.size, save.frame.size, cancel.frame.size)
    }

    /// Waits until `element.isEnabled` matches.
    private func waitUntil(_ element: XCUIElement, isEnabled: Bool, timeout: TimeInterval = 15) -> Bool {
        let predicate = NSPredicate(format: "enabled == %@", NSNumber(value: isEnabled))
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
