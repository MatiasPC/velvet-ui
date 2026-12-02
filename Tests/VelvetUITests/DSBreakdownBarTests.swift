import XCTest
import SwiftUI
@testable import VelvetUI

// Every code snippet on docs/components/DSBreakdownBar.md lives here verbatim,
// so a drifting API breaks the build instead of the docs.
enum DocSnippetsBreakdownBar {
    struct StorageDemo: View {
        @State private var part: String?

        private let usage = [
            DSBreakdownSegment("Photos", value: 61.4),
            DSBreakdownSegment("Apps", value: 38.2),
            DSBreakdownSegment("Messages", value: 12.9),
            DSBreakdownSegment("System", value: 9.6),
        ]

        var body: some View {
            DSCard {
                VStack(alignment: .leading, spacing: DSSpacing.sm) {
                    Text("iPhone storage").ds(.title3)
                    DSBreakdownBar(usage, total: 128, selection: $part, accessibilityLabel: "Storage")
                    if let part, let gigabytes = usage.first(where: { $0.label == part })?.value {
                        Text("\(part): \(gigabytes.formatted()) GB").ds(.footnote)
                    }
                }
            }
        }
    }

    struct MacrosDemo: View {
        @DSThemed private var theme

        var body: some View {
            DSBreakdownBar([
                DSBreakdownSegment("Carbs", value: 52, color: theme.palette.warning),
                DSBreakdownSegment("Protein", value: 31, color: theme.palette.success),
                DSBreakdownSegment("Fat", value: 17, color: theme.palette.info),
            ], accessibilityLabel: "Macros")
        }
    }

    struct BudgetDemo: View {
        let spending: [DSBreakdownSegment]

        var body: some View {
            DSBreakdownBar(spending, total: 2000, restLabel: "left", accessibilityLabel: "October budget")
        }
    }
}

@MainActor
final class DSBreakdownBarTests: XCTestCase {
    typealias L = DSBreakdownBarLogic

    func testBodiesBuild() {
        _ = DocSnippetsBreakdownBar.StorageDemo().body
        _ = DocSnippetsBreakdownBar.MacrosDemo().body
        _ = DocSnippetsBreakdownBar.BudgetDemo(spending: [DSBreakdownSegment("Rent", value: 1200)]).body
        _ = DSBreakdownBar([]).body
        _ = DSBreakdownBar(
            [DSBreakdownSegment("A", value: .nan), DSBreakdownSegment("B", value: -3, color: .red)],
            total: .infinity,
            selection: .constant("B"),
            restLabel: "left",
            showsLegend: false,
            accessibilityLabel: "Odd"
        ).body
    }

    func testASegmentIsIdentifiedByItsLabel() {
        let photos = DSBreakdownSegment("Photos", value: 3)
        XCTAssertEqual(photos.id, "Photos")
        XCTAssertNil(photos.color, "No color means a step of the theme accent.")
        XCTAssertEqual(photos, DSBreakdownSegment("Photos", value: 3))
    }

    // MARK: Shares

    func testSharesFillTheBarWithoutATotal() {
        let shares = L.shares([30, 10], total: nil)
        XCTAssertEqual(shares.parts, [0.75, 0.25])
        XCTAssertEqual(shares.rest, 0)
    }

    func testALargerTotalLeavesTheRestFree() {
        let shares = L.shares([64, 32], total: 128)
        XCTAssertEqual(shares.parts, [0.5, 0.25])
        XCTAssertEqual(shares.rest, 0.25)
    }

    func testATotalSmallerThanTheSumIsIgnored() {
        // Over budget: the parts fill the bar, nothing is free.
        let shares = L.shares([1500, 900], total: 2000)
        XCTAssertEqual(shares.parts[0], 0.625, accuracy: 1e-12)
        XCTAssertEqual(shares.parts[1], 0.375, accuracy: 1e-12)
        XCTAssertEqual(shares.rest, 0)
    }

    func testNegativeAndNonFiniteAmountsCountAsZero() {
        let shares = L.shares([-5, .nan, .infinity, 10], total: -.infinity)
        XCTAssertEqual(shares.parts, [0, 0, 0, 1])
        XCTAssertEqual(shares.rest, 0)
    }

    func testNothingToShowIsAllZero() {
        XCTAssertEqual(L.shares([0, 0], total: nil).parts, [0, 0])
        XCTAssertEqual(L.shares([], total: nil).rest, 0)
        XCTAssertEqual(L.shares([0], total: 0).rest, 0)
        // A total with no parts is all free space.
        XCTAssertEqual(L.shares([0], total: 100).rest, 1)
    }

    // MARK: Percentages

    func testPercentagesAlwaysAddUpToOneHundred() {
        // Thirds round to 33 each; the largest remainder (a tie, so the first) gets the point.
        XCTAssertEqual(L.percentages([1, 1, 1]), [34, 33, 33])
        // 47.6 / 31.4 / 21.0 → 48 / 31 / 21.
        XCTAssertEqual(L.percentages([0.476, 0.314, 0.21]), [48, 31, 21])
        for shares in [[0.1, 0.2, 0.7], [0.333, 0.333, 0.334], [0.005, 0.005, 0.99], [3, 7, 11, 13, 17]] {
            XCTAssertEqual(L.percentages(shares).reduce(0, +), 100, "\(shares)")
        }
    }

    func testPercentagesOfNothingAreZero() {
        XCTAssertEqual(L.percentages([0, 0]), [0, 0])
        XCTAssertEqual(L.percentages([]), [])
        XCTAssertEqual(L.percentages([.nan, 1]), [0, 100])
    }

    func testATinyPartReadsLessThanOnePercent() {
        XCTAssertEqual(L.percentText(0, share: 0.003), "<1%")
        XCTAssertEqual(L.percentText(0, share: 0), "0%")
        XCTAssertEqual(L.percentText(41, share: 0.41), "41%")
    }

    // MARK: Widths

    func testWidthsFollowTheSharesAfterTheGaps() {
        // 204 pt minus two 2 pt gaps leaves 200 pt to share.
        let widths = L.widths([0.5, 0.25, 0.25], in: 204, spacing: 2, minimum: 4)
        XCTAssertEqual(widths, [100, 50, 50])
    }

    func testAPieceWithNoShareTakesNoWidthAndNoGap() {
        let widths = L.widths([0.5, 0, 0.5], in: 102, spacing: 2, minimum: 4)
        XCTAssertEqual(widths, [50, 0, 50])
    }

    func testATinyPieceIsKeptVisibleAtTheMinimum() {
        let widths = L.widths([0.99, 0.01], in: 102, spacing: 2, minimum: 4)
        XCTAssertEqual(widths[1], 4, "1% of 100 pt is 1 pt; it's held at the 4 pt minimum.")
        XCTAssertEqual(widths[0], 96, "The big piece gives up the difference.")
        XCTAssertEqual(widths.reduce(0, +) + 2, 102, accuracy: 1e-9)
    }

    func testPinningOnePieceCanPushAnotherUnderTheMinimum() {
        // 100 pt of room, a 10 pt minimum. The 1% piece is pinned first; the
        // 10.5% piece's share of the 90 pt left (9.5 pt) is then under it too.
        let widths = L.widths([0.01, 0.105, 0.885], in: 104, spacing: 2, minimum: 10)
        XCTAssertEqual(widths, [10, 10, 80])
    }

    func testANarrowBarSharesTheRoomEvenly() {
        // Room for 3 × 2 pt: the minimum drops to what fits.
        let widths = L.widths([0.98, 0.01, 0.01], in: 10, spacing: 2, minimum: 4)
        XCTAssertEqual(widths.reduce(0, +) + 4, 10, accuracy: 1e-9)
        XCTAssertTrue(widths.allSatisfy { $0 >= 2 - 1e-9 }, "\(widths)")
    }

    func testAnUnmeasuredBarHasNoWidths() {
        XCTAssertEqual(L.widths([0.5, 0.5], in: 0, spacing: 2, minimum: 4), [0, 0])
        XCTAssertEqual(L.widths([0.5, 0.5], in: 1, spacing: 2, minimum: 4), [0, 0], "No room once the gap is taken")
        XCTAssertEqual(L.widths([0, 0], in: 100, spacing: 2, minimum: 4), [0, 0])
        XCTAssertEqual(L.widths([0.5], in: .nan, spacing: 2, minimum: 4), [0])
    }

    // MARK: Touch

    func testATouchPicksThePieceUnderIt() {
        let widths: [CGFloat] = [100, 50, 0, 50]
        XCTAssertEqual(L.piece(atX: 0, widths: widths, spacing: 2), 0)
        XCTAssertEqual(L.piece(atX: 99, widths: widths, spacing: 2), 0)
        XCTAssertEqual(L.piece(atX: 101, widths: widths, spacing: 2), 0, "A gap belongs to the piece before it")
        XCTAssertEqual(L.piece(atX: 102, widths: widths, spacing: 2), 1)
        XCTAssertEqual(L.piece(atX: 160, widths: widths, spacing: 2), 3, "A piece with no width is skipped")
        XCTAssertEqual(L.piece(atX: 204, widths: widths, spacing: 2), 3, "The far edge is still the last piece")
    }

    func testATouchOutsideTheBarPicksNothing() {
        let widths: [CGFloat] = [100, 50]
        XCTAssertNil(L.piece(atX: -1, widths: widths, spacing: 2))
        XCTAssertNil(L.piece(atX: 153, widths: widths, spacing: 2))
        XCTAssertNil(L.piece(atX: .nan, widths: widths, spacing: 2))
        XCTAssertNil(L.piece(atX: 10, widths: [0, 0], spacing: 2))
    }

    // MARK: Colors

    func testTheDefaultRampRunsFromTheFullAccentDown() {
        XCTAssertEqual(L.opacity(at: 0, count: 1), 1)
        XCTAssertEqual(L.opacity(at: 0, count: 4), 1)
        XCTAssertEqual(L.opacity(at: 3, count: 4), L.minimumOpacity, accuracy: 1e-12)
        XCTAssertGreaterThan(L.opacity(at: 1, count: 4), L.opacity(at: 2, count: 4))
        XCTAssertEqual(L.opacity(at: 9, count: 4), L.minimumOpacity, accuracy: 1e-12, "Clamped past the end")
    }

    // MARK: VoiceOver

    func testSteppingWalksThePartsThatShow() {
        let visible = [0, 2, 3]
        XCTAssertEqual(L.step(from: nil, by: 1, in: visible), 0, "The first swipe starts on the first part")
        XCTAssertEqual(L.step(from: 0, by: 1, in: visible), 2, "An empty part is skipped")
        XCTAssertEqual(L.step(from: 2, by: -1, in: visible), 0)
        XCTAssertNil(L.step(from: 3, by: 1, in: visible), "Stops at the end")
        XCTAssertNil(L.step(from: 0, by: -1, in: visible), "Stops at the start")
        XCTAssertNil(L.step(from: nil, by: 1, in: []))
    }

    func testTheSpokenValues() {
        XCTAssertEqual(L.accessibilityValue(label: "Photos", percent: 41, share: 0.41), "Photos, 41%")
        XCTAssertEqual(L.accessibilityValue(label: "Other", percent: 0, share: 0.002), "Other, <1%")

        XCTAssertEqual(
            L.summary(labels: ["Photos", "Apps", "Empty"], percentages: [48, 30, 0, 22], shares: [0.48, 0.3, 0], rest: (22, 0.22), restLabel: "free"),
            "Photos 48%, Apps 30%, 22% free",
            "Parts with nothing are left out; the rest comes last"
        )
        XCTAssertEqual(L.summary(labels: ["A"], percentages: [100, 0], shares: [1], rest: (0, 0), restLabel: "free"), "A 100%")
        XCTAssertEqual(L.summary(labels: [], percentages: [0], shares: [], rest: (0, 0), restLabel: "free"), "No data")
    }

    func testEndToEndAStorageBarReadsWhatItShows() {
        let values = [61.4, 38.2, 12.9, 9.6]
        let shares = L.shares(values, total: 128)
        let percentages = L.percentages(shares.parts + [shares.rest])
        XCTAssertEqual(percentages, [48, 30, 10, 7, 5])
        XCTAssertEqual(
            L.summary(labels: ["Photos", "Apps", "Messages", "System"], percentages: percentages, shares: shares.parts, rest: (percentages[4], shares.rest), restLabel: "free"),
            "Photos 48%, Apps 30%, Messages 10%, System 7%, 5% free"
        )
    }

    // MARK: Motion

    func testTheEntranceIsStaggeredAndCapped() {
        XCTAssertEqual(L.revealDelay(index: 0), 0)
        XCTAssertEqual(L.revealDelay(index: 1), L.revealStep, accuracy: 1e-12)
        XCTAssertEqual(L.revealDelay(index: 100), L.maxRevealDelay)
        XCTAssertEqual(L.revealDelay(index: -3), 0)
    }
}
