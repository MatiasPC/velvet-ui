import XCTest

/// DSBadge, DSCountBadge and DSAvatar on their stages. Badges are plain text, so
/// the test reads them as VoiceOver does and checks that they grow with Dynamic
/// Type (they were fixed-size). Avatars are found by the person's name, which is
/// what VoiceOver reads (it used to read the initials, or nothing for a photo).
final class DSBadgeUITests: XCTestCase {
    @MainActor
    func testAvatarIsAnImageNamedAfterThePerson() {
        let app = StageLauncher.launch("DSAvatar")
        for name in ["Ada Lovelace", "John Doe", "Jane Smith", "Bob Marley"] {
            let avatar = app.element(name)
            XCTAssertTrue(avatar.waitForExistence(timeout: 5), "No avatar named \"\(name)\".")
            XCTAssertEqual(avatar.elementType, .image, "\"\(name)\" isn't announced as an image.")
        }
        StageLauncher.attachScreenshot(app, named: "DSAvatar · named", to: self)
    }

    @MainActor
    func testCountBadgeShowsAndCapsTheCount() {
        let app = StageLauncher.launch("DSBadge")
        for text in ["New", "Active", "Beta", "5", "24", "99+"] {
            XCTAssertTrue(app.staticTexts[text].firstMatch.waitForExistence(timeout: 5), "No badge reading \"\(text)\".")
        }
        XCTAssertFalse(app.staticTexts["120"].exists, "A count above 99 should read \"99+\".")
    }

    @MainActor
    func testBadgesGrowWithDynamicType() {
        let regular = heights(of: ["Active", "99+"], extraArguments: [])
        let larger = heights(of: ["Active", "99+"], extraArguments: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL",
        ])
        XCTAssertGreaterThan(larger[0], regular[0] * 1.3, "DSBadge text didn't scale (\(regular[0]) → \(larger[0])).")
        XCTAssertGreaterThan(larger[1], regular[1], "DSCountBadge didn't scale (\(regular[1]) → \(larger[1])).")
    }

    /// Launches the badge stage and reads the height of each badge text.
    @MainActor
    private func heights(of texts: [String], extraArguments: [String]) -> [CGFloat] {
        let app = StageLauncher.launch("DSBadge", extraArguments: extraArguments)
        StageLauncher.settle()
        StageLauncher.attachScreenshot(app, named: "DSBadge · \(extraArguments.last ?? "default size")", to: self)
        return texts.map { text in
            let element = app.staticTexts[text].firstMatch
            XCTAssertTrue(element.waitForExistence(timeout: 5), "No badge reading \"\(text)\".")
            return element.frame.height
        }
    }
}
