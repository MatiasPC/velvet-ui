import XCTest
import SwiftUI
@testable import VelvetUI

/// Pins `DSBadge` / `DSCountBadge` / `DSAvatar` rules: what a count badge shows, the
/// Dynamic Type cap, an avatar's initials, its VoiceOver name and a safe size.
/// Doc snippets for these live in `DocSnippetsDisplayTests`.
final class DSBadgeTests: XCTestCase {
    typealias Logic = DSBadgeLogic

    // MARK: - Count badge

    func testNoBadgeAtZeroOrBelow() {
        XCTAssertNil(Logic.countText(0))
        XCTAssertNil(Logic.countText(-3))
        XCTAssertNil(Logic.countText(Int.min))
    }

    func testCountsUpTo99AreShownAsIs() {
        XCTAssertEqual(Logic.countText(1), "1")
        XCTAssertEqual(Logic.countText(42), "42")
        XCTAssertEqual(Logic.countText(99), "99")
    }

    func testCountsAbove99Cap() {
        XCTAssertEqual(Logic.countText(100), "99+")
        XCTAssertEqual(Logic.countText(Int.max), "99+")
        XCTAssertEqual(Logic.overflowText, "99+")
    }

    func testCountBadgeFollowsDynamicTypeOnlyUpToXXXLarge() {
        XCTAssertEqual(Logic.countBadgeLargestTypeSize, .xxxLarge)
        XCTAssertTrue(Logic.countBadgeLargestTypeSize > .large, "The badge must still grow past the default size.")
        XCTAssertTrue(Logic.countBadgeLargestTypeSize < .accessibility1)
    }

    // MARK: - Initials

    func testFirstAndLastWords() {
        XCTAssertEqual(Logic.initials(for: "Ada Lovelace"), "AL")
        XCTAssertEqual(Logic.initials(for: "Ada King Lovelace"), "AL")
        XCTAssertEqual(Logic.initials(for: "Linus"), "L")
    }

    func testInitialsAreUpperCased() {
        XCTAssertEqual(Logic.initials(for: "grace hopper"), "GH")
        XCTAssertEqual(Logic.initials(for: "josé maría"), "JM")
    }

    func testExtraWhitespaceIsIgnored() {
        XCTAssertEqual(Logic.initials(for: "  Ada   Lovelace \n"), "AL")
        XCTAssertEqual(Logic.initials(for: "Ada\tLovelace"), "AL")
    }

    func testWordsThatDontStartWithALetterAreSkipped() {
        XCTAssertEqual(Logic.initials(for: "Ada Lovelace (she/her)"), "AL")
        XCTAssertEqual(Logic.initials(for: "Ada — Lovelace"), "AL")
        XCTAssertEqual(Logic.initials(for: "🦊 Fox"), "F")
        XCTAssertEqual(Logic.initials(for: "@ada"), "")
    }

    func testDigitsCount() {
        XCTAssertEqual(Logic.initials(for: "R2 D2"), "RD")
        XCTAssertEqual(Logic.initials(for: "42"), "4")
    }

    func testOneCharacterPerInitialEvenWhenUpperCasingExpands() {
        XCTAssertEqual(Logic.initials(for: "ßen Ölz"), "SÖ")
    }

    func testOtherScriptsKeepTheirFirstCharacter() {
        XCTAssertEqual(Logic.initials(for: "山田 太郎"), "山太")
        XCTAssertEqual(Logic.initials(for: "Анна Каренина"), "АК")
    }

    func testNoInitialsForANameWithoutLetters() {
        XCTAssertEqual(Logic.initials(for: ""), "")
        XCTAssertEqual(Logic.initials(for: "   "), "")
        XCTAssertEqual(Logic.initials(for: "🙂 🎉"), "")
    }

    // MARK: - VoiceOver name

    func testAvatarIsNamedAfterThePerson() {
        XCTAssertEqual(Logic.accessibilityLabel(for: "Ada Lovelace"), "Ada Lovelace")
        XCTAssertEqual(Logic.accessibilityLabel(for: "  Ada Lovelace \n"), "Ada Lovelace")
        XCTAssertEqual(Logic.accessibilityLabel(for: "🦊"), "🦊")
    }

    func testBlankNameIsHidden() {
        XCTAssertNil(Logic.accessibilityLabel(for: ""))
        XCTAssertNil(Logic.accessibilityLabel(for: " \n\t"))
    }

    // MARK: - Size

    func testAvatarSizeIsDrawable() {
        XCTAssertEqual(Logic.avatarSize(40), 40)
        XCTAssertEqual(Logic.avatarSize(0), 0)
        XCTAssertEqual(Logic.avatarSize(-8), 0)
        XCTAssertEqual(Logic.avatarSize(.nan), 0)
        XCTAssertEqual(Logic.avatarSize(.infinity), 0)
    }

    // MARK: - Views build

    @MainActor
    func testViewsBuild() {
        _ = DSBadge("Beta").body
        _ = DSBadge("Draft", variant: .outline).body
        _ = DSCountBadge(count: 0).body
        _ = DSCountBadge(count: 120).body
        _ = DSAvatar(name: "Ada Lovelace").body
        _ = DSAvatar(name: "", size: -1).body
        _ = DSAvatar(name: "Ada", size: .nan).body
    }
}
