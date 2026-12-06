import XCTest
import SwiftUI
@testable import VelvetUI

// Every code snippet on docs/components/DSCompareSlider.md lives here verbatim,
// so a drifting API breaks the build instead of the docs.
enum DocSnippetsCompareSlider {
    struct RenovationCard: View {
        @State private var split = 0.5

        var body: some View {
            DSCard {
                VStack(alignment: .leading, spacing: DSSpacing.sm) {
                    Text("Kitchen").ds(.title3)
                    DSCompareSlider(position: $split, accessibilityLabel: "Kitchen, before and after") {
                        Image("kitchen-before").resizable().scaledToFill()
                    } after: {
                        Image("kitchen-after").resizable().scaledToFill()
                    }
                    .aspectRatio(4 / 3, contentMode: .fit)
                }
            }
        }
    }

    struct FilterPreview: View {
        let photo: Image
        @State private var split = 0.5

        var body: some View {
            VStack(spacing: DSSpacing.lg) {
                // Your own names for the two sides.
                DSCompareSlider(position: $split, beforeLabel: "Original", afterLabel: "Vivid",
                                accessibilityLabel: "Filter") {
                    photo.resizable().scaledToFill().grayscale(1)
                } after: {
                    photo.resizable().scaledToFill()
                }
                .aspectRatio(3 / 2, contentMode: .fit)
                // No labels: VoiceOver still says "Before" and "After".
                DSCompareSlider(position: $split, beforeLabel: nil, afterLabel: nil) {
                    photo.resizable().scaledToFill().blur(radius: DSSpacing.xs)
                } after: {
                    photo.resizable().scaledToFill()
                }
                .aspectRatio(3 / 2, contentMode: .fit)
                // Dimmed and inert.
                DSCompareSlider(position: $split) {
                    photo.resizable().scaledToFill().grayscale(1)
                } after: {
                    photo.resizable().scaledToFill()
                }
                .aspectRatio(3 / 2, contentMode: .fit)
                .disabled(true)
            }
        }
    }
}

/// The rules behind `DSCompareSlider`: touch to position, the axis lock, the
/// side labels, the spoken value, the VoiceOver step and the haptic beat. All
/// of it lives in `DSCompareSliderLogic` and `DSCompareSliderFeedback`, which
/// hold no view state.
@MainActor
final class DSCompareSliderTests: XCTestCase {
    typealias Logic = DSCompareSliderLogic

    // MARK: - Position

    func testClampKeepsThePositionInRangeAndSplitsNaNEvenly() {
        XCTAssertEqual(Logic.clamped(0.3), 0.3)
        XCTAssertEqual(Logic.clamped(-1), 0)
        XCTAssertEqual(Logic.clamped(2), 1)
        XCTAssertEqual(Logic.clamped(.infinity), 1)
        XCTAssertEqual(Logic.clamped(-.infinity), 0)
        XCTAssertEqual(Logic.clamped(.nan), 0.5)
    }

    func testATouchMapsStraightAcrossTheWidth() {
        XCTAssertEqual(Logic.position(atX: 50, width: 200), 0.25)
        XCTAssertEqual(Logic.position(atX: 200, width: 200), 1)
        XCTAssertEqual(Logic.position(atX: 0, width: 200), 0)
    }

    func testATouchOutsideHoldsAtTheEnds() {
        XCTAssertEqual(Logic.position(atX: -30, width: 200), 0)
        XCTAssertEqual(Logic.position(atX: 260, width: 200), 1)
    }

    func testNoPositionBeforeTheSliderIsMeasured() {
        XCTAssertNil(Logic.position(atX: 10, width: 0))
        XCTAssertNil(Logic.position(atX: 10, width: -5))
        XCTAssertNil(Logic.position(atX: 10, width: .infinity))
        XCTAssertNil(Logic.position(atX: .nan, width: 200))
    }

    // MARK: - Axis lock

    func testASidewaysDragDrivesTheHandleAndAVerticalOneScrolls() {
        XCTAssertTrue(Logic.isHorizontal(CGSize(width: 10, height: 2)))
        XCTAssertTrue(Logic.isHorizontal(CGSize(width: -10, height: 3)))
        XCTAssertFalse(Logic.isHorizontal(CGSize(width: 2, height: 10)))
        XCTAssertFalse(Logic.isHorizontal(CGSize(width: 3, height: -10)))
        // An exact diagonal goes to the handle.
        XCTAssertTrue(Logic.isHorizontal(CGSize(width: 6, height: 6)))
    }

    // MARK: - Side labels

    func testEachSideShowsItsShare() {
        XCTAssertEqual(Logic.share(of: .before, at: 0.3), 0.3, accuracy: 1e-12)
        XCTAssertEqual(Logic.share(of: .after, at: 0.3), 0.7, accuracy: 1e-12)
        XCTAssertEqual(Logic.share(of: .before, at: 5), 1)
        XCTAssertEqual(Logic.share(of: .after, at: 5), 0)
    }

    func testALabelFadesOutAsItsSideNarrows() {
        let fade = Logic.labelFade
        let middle = (fade.lowerBound + fade.upperBound) / 2
        XCTAssertEqual(Logic.labelOpacity(.before, at: 0.5), 1)
        XCTAssertEqual(Logic.labelOpacity(.before, at: fade.upperBound), 1, accuracy: 1e-12)
        XCTAssertEqual(Logic.labelOpacity(.before, at: middle), 0.5, accuracy: 1e-9)
        XCTAssertEqual(Logic.labelOpacity(.before, at: fade.lowerBound), 0, accuracy: 1e-12)
        XCTAssertEqual(Logic.labelOpacity(.before, at: 0), 0)
        // The after label mirrors it.
        XCTAssertEqual(Logic.labelOpacity(.after, at: 0.5), 1)
        XCTAssertEqual(Logic.labelOpacity(.after, at: 1 - middle), 0.5, accuracy: 1e-9)
        XCTAssertEqual(Logic.labelOpacity(.after, at: 1), 0)
    }

    func testBothLabelsShowAtAnEvenSplit() {
        XCTAssertEqual(Logic.labelOpacity(.before, at: 0.5), Logic.labelOpacity(.after, at: 0.5))
        XCTAssertLessThan(Logic.labelFade.upperBound, 0.5)
    }

    // MARK: - VoiceOver

    func testTheSpokenValueNamesBothSidesAndAddsUpTo100() {
        XCTAssertEqual(
            Logic.accessibilityValue(position: 0.6, beforeLabel: "Before", afterLabel: "After"),
            "Before 60 percent, After 40 percent"
        )
        XCTAssertEqual(
            Logic.accessibilityValue(position: 0.555, beforeLabel: "Original", afterLabel: "Vivid"),
            "Original 56 percent, Vivid 44 percent"
        )
        XCTAssertEqual(
            Logic.accessibilityValue(position: .nan, beforeLabel: "Before", afterLabel: "After"),
            "Before 50 percent, After 50 percent"
        )
        XCTAssertEqual(
            Logic.accessibilityValue(position: 3, beforeLabel: "Before", afterLabel: "After"),
            "Before 100 percent, After 0 percent"
        )
    }

    func testASwipeMovesOntoTheNextTenth() {
        XCTAssertEqual(Logic.adjusted(0.5, direction: 1), 0.6, accuracy: 1e-9)
        XCTAssertEqual(Logic.adjusted(0.5, direction: -1), 0.4, accuracy: 1e-9)
        XCTAssertEqual(Logic.adjusted(0.47, direction: 1), 0.5, accuracy: 1e-9)
        XCTAssertEqual(Logic.adjusted(0.47, direction: -1), 0.4, accuracy: 1e-9)
        XCTAssertEqual(Logic.adjusted(0.95, direction: 1), 1, accuracy: 1e-9)
    }

    func testASwipeHoldsAtTheEnds() {
        XCTAssertEqual(Logic.adjusted(1, direction: 1), 1)
        XCTAssertEqual(Logic.adjusted(0, direction: -1), 0)
        XCTAssertEqual(Logic.adjusted(.nan, direction: 1), 0.6, accuracy: 1e-9)
    }

    func testTenSwipesCrossTheWholeSliderWithoutDrifting() {
        var position = 0.0
        var swipes = 0
        while position < 1, swipes < 20 {
            position = Logic.adjusted(position, direction: 1)
            swipes += 1
        }
        XCTAssertEqual(swipes, 10)
        XCTAssertEqual(position, 1)
        // Each stop is a clean tenth, so the spoken value steps by 10.
        XCTAssertEqual(
            Logic.accessibilityValue(position: Logic.adjusted(0.6, direction: 1), beforeLabel: "Before", afterLabel: "After"),
            "Before 70 percent, After 30 percent"
        )
    }

    // MARK: - Haptics

    func testTheMiddleIsReachedOrPassedNotLeft() {
        XCTAssertTrue(Logic.crossesMiddle(from: 0.4, to: 0.5))
        XCTAssertTrue(Logic.crossesMiddle(from: 0.4, to: 0.6))
        XCTAssertTrue(Logic.crossesMiddle(from: 0.6, to: 0.4))
        XCTAssertTrue(Logic.crossesMiddle(from: 0.6, to: 0.5))
        XCTAssertFalse(Logic.crossesMiddle(from: 0.5, to: 0.6))
        XCTAssertFalse(Logic.crossesMiddle(from: 0.5, to: 0.4))
        XCTAssertFalse(Logic.crossesMiddle(from: 0.3, to: 0.4))
    }

    func testADragTicksOnCatchAndAtTheMiddleAndClicksAtTheEnds() {
        var feedback = DSCompareSliderFeedback()
        XCTAssertEqual(feedback.begin(at: 0.3), .selection)
        XCTAssertNil(feedback.haptic(for: 0.35))
        XCTAssertEqual(feedback.haptic(for: 0.55), .selection)
        XCTAssertNil(feedback.haptic(for: 0.8))
        XCTAssertEqual(feedback.haptic(for: 1), .rigid)
        // Resting on an end is silent; leaving and coming back clicks again.
        XCTAssertNil(feedback.haptic(for: 1))
        XCTAssertNil(feedback.haptic(for: 0.9))
        XCTAssertEqual(feedback.haptic(for: 1), .rigid)
        // A fling from end to end gives the end's click, not the middle's tick.
        XCTAssertEqual(feedback.haptic(for: 0), .rigid)
    }

    func testADragThatStartsAtAnEndStaysSilentThere() {
        var feedback = DSCompareSliderFeedback()
        XCTAssertEqual(feedback.begin(at: 0), .selection)
        XCTAssertNil(feedback.haptic(for: 0))
        XCTAssertNil(feedback.haptic(for: 0.2))
    }

    func testResetForgetsTheLastDrag() {
        var feedback = DSCompareSliderFeedback()
        _ = feedback.begin(at: 0.4)
        feedback.reset()
        XCTAssertNil(feedback.last)
        // Without a catch the first move only records where it is.
        XCTAssertNil(feedback.haptic(for: 1))
        XCTAssertNil(feedback.haptic(for: 1))
    }
}
