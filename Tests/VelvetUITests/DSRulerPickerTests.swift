import XCTest
import SwiftUI
@testable import VelvetUI

// Every code snippet on docs/components/DSRulerPicker.md lives here verbatim,
// so a drifting API breaks the build instead of the docs.
enum DocSnippetsRulerPicker {
    struct WeightDemo: View {
        @State private var weight: Double = 68.4

        var body: some View {
            DSScreen(backdrop: true) {
                DSCard {
                    VStack(spacing: DSSpacing.md) {
                        Text(weight.formatted(.number.precision(.fractionLength(1))) + " kg")
                            .ds(.displayMedium)
                        DSRulerPicker(value: $weight, in: 30...200, step: 0.1,
                                      accessibilityLabel: "Weight, kilograms")
                    }
                }
                .dsScreenPadding()
            }
        }
    }

    struct RulerPickerVariantsDemo: View {
        @State private var height: Double = 172
        @State private var tip: Double = 18

        var body: some View {
            VStack(spacing: DSSpacing.xl) {
                // Whole centimetres: a label every 10, a half tick every 5.
                DSRulerPicker(value: $height, in: 120...220, accessibilityLabel: "Height")
                // Your own needle colour.
                DSRulerPicker(value: $tip, in: 0...30, accent: DSColors.secondary,
                              accessibilityLabel: "Tip, percent")
                // Dimmed and inert.
                DSRulerPicker(value: $tip, in: 0...30).disabled(true)
            }
        }
    }
}

/// The rules behind `DSRulerPicker`: what a drag and a flick mean, where the
/// ticks sit and how tall they are, the labels and the haptic beat. All of it
/// lives in `DSRulerPickerLogic` and `DSRulerPickerFeedback`, which hold no
/// view state.
@MainActor
final class DSRulerPickerTests: XCTestCase {
    private let en = Locale(identifier: "en_US")
    private let height = DSRulerPickerLogic(bounds: 120...220, step: 1, spacing: 10)
    private let weight = DSRulerPickerLogic(bounds: 30...200, step: 0.1, spacing: 10)

    // MARK: - Dragging

    func testDraggingLeftBringsHigherValuesUnderTheNeedle() {
        XCTAssertEqual(height.value(from: 170, translation: -100), 180, accuracy: 1e-9)
        XCTAssertEqual(height.value(from: 170, translation: 200), 150, accuracy: 1e-9)
        XCTAssertEqual(height.value(from: 170, translation: -35), 173.5, accuracy: 1e-9,
                       "The tape follows the finger between notches.")
        XCTAssertEqual(weight.value(from: 68.4, translation: -10), 68.5, accuracy: 1e-9)
    }

    func testDraggingHoldsAtTheEnds() {
        XCTAssertEqual(height.value(from: 170, translation: 5_000), 120)
        XCTAssertEqual(height.value(from: 170, translation: -5_000), 220)
        XCTAssertEqual(height.value(from: 170, translation: .infinity), 170)
        XCTAssertEqual(height.value(from: 170, translation: .nan), 170)
    }

    func testAReleaseSnapsAndAFlickCarriesOn() {
        XCTAssertEqual(height.restingValue(from: 170, translation: -34, predictedTranslation: -34), 173)
        XCTAssertEqual(height.restingValue(from: 170, translation: -36, predictedTranslation: -36), 174)
        XCTAssertEqual(height.restingValue(from: 170, translation: -100, predictedTranslation: -400), 210,
                       "The predicted end of a flick decides where the tape rests.")
        XCTAssertEqual(height.restingValue(from: 170, translation: 100, predictedTranslation: 2_000), 120)
        XCTAssertEqual(weight.restingValue(from: 68.4, translation: -14, predictedTranslation: -14), 68.5, accuracy: 1e-9)
    }

    func testRestingBeforeLiftingCancelsTheFlick() {
        // A still finger sends no updates, so the prediction keeps the last speed.
        XCTAssertEqual(height.restingValue(from: 170, translation: -100, predictedTranslation: -135,
                                           restBeforeLift: 0.3), 180)
        XCTAssertEqual(height.restingValue(from: 170, translation: -100, predictedTranslation: -135,
                                           restBeforeLift: 0.02), 184)
        XCTAssertEqual(height.restingValue(from: 170, translation: -100, predictedTranslation: -135,
                                           restBeforeLift: DSRulerPickerLogic.flickWindow), 180)
        XCTAssertEqual(height.restingValue(from: 170, translation: -100, predictedTranslation: -135,
                                           restBeforeLift: .infinity), 180)
    }

    func testOffsetIsTheDistanceFromTheNeedle() {
        XCTAssertEqual(height.offset(of: 175, display: 170), 50)
        XCTAssertEqual(height.offset(of: 165, display: 170), -50)
        XCTAssertEqual(height.offset(of: 170, display: 170.5), -5)
    }

    func testABadStepOrSpacingFallsBackToOne() {
        let zero = DSRulerPickerLogic(bounds: 0...10, step: 0, spacing: 10)
        XCTAssertEqual(zero.step, 1)
        XCTAssertEqual(DSRulerPickerLogic(bounds: 0...10, step: -2, spacing: 10).step, 1)
        XCTAssertEqual(DSRulerPickerLogic(bounds: 0...10, step: .nan, spacing: 10).step, 1)
        XCTAssertEqual(DSRulerPickerLogic(bounds: 0...10, step: 1, spacing: 0).spacing, 1)
    }

    // MARK: - Ticks

    func testOnlyTheTicksNearTheNeedleAreDrawn() {
        let ticks = height.ticks(display: 170, halfWidth: 50)
        XCTAssertEqual(ticks.first?.value, 164)
        XCTAssertEqual(ticks.last?.value, 176)
        XCTAssertEqual(ticks.count, 13)
        XCTAssertEqual(ticks.first(where: { $0.value == 170 })?.offset, 0)
    }

    func testNoTicksPastTheEnds() {
        let low = height.ticks(display: 120, halfWidth: 50)
        XCTAssertEqual(low.first?.value, 120)
        XCTAssertEqual(low.first?.offset, 0)
        let high = height.ticks(display: 220, halfWidth: 50)
        XCTAssertEqual(high.last?.value, 220)
        XCTAssertTrue(DSRulerPickerLogic(bounds: 0...0, step: 1, spacing: 10)
            .ticks(display: 0, halfWidth: 100).map(\.value) == [0])
        XCTAssertTrue(height.ticks(display: 170, halfWidth: -1).isEmpty)
    }

    func testMajorAndHalfTicksCountFromZero() {
        let kinds = Dictionary(uniqueKeysWithValues: height.ticks(display: 170, halfWidth: 60).map { ($0.value, $0.kind) })
        XCTAssertEqual(kinds[170], .major)
        XCTAssertEqual(kinds[165], .mid)
        XCTAssertEqual(kinds[171], .minor)

        let offset = DSRulerPickerLogic(bounds: 35...200, step: 1, spacing: 10)
        XCTAssertEqual(offset.kind(ofNotch: 0), .mid, "35 is a half tick, not a major one.")
        XCTAssertEqual(offset.kind(ofNotch: 5), .major, "40 is major.")

        let tenths = weight.ticks(display: 68.4, halfWidth: 60)
        XCTAssertEqual(tenths.first { abs($0.value - 68) < 1e-9 }?.kind, .major)
        XCTAssertEqual(tenths.first { abs($0.value - 68.5) < 1e-9 }?.kind, .mid)
    }

    func testAnOffGridLowerBoundCountsFromItself() {
        let logic = DSRulerPickerLogic(bounds: 0.25...10, step: 1, spacing: 10)
        XCTAssertEqual(logic.kind(ofNotch: 0), .major)
        XCTAssertEqual(logic.kind(ofNotch: 5), .mid)
        XCTAssertEqual(logic.kind(ofNotch: 3), .minor)
    }

    func testAnOffGridUpperBoundGetsItsOwnTick() {
        let logic = DSRulerPickerLogic(bounds: 0...10, step: 3, spacing: 10)
        let values = logic.ticks(display: 9, halfWidth: 100).map(\.value)
        XCTAssertEqual(values, [0, 3, 6, 9, 10])
    }

    func testAHugeRangeStaysBounded() {
        let logic = DSRulerPickerLogic(bounds: 0...1e15, step: 0.001, spacing: 10)
        let ticks = logic.ticks(display: 5e14, halfWidth: 200)
        XCTAssertLessThanOrEqual(ticks.count, 44)
    }

    // MARK: - Labels and VoiceOver

    func testLabelsUseTheDecimalsTheStepNeeds() {
        XCTAssertEqual(height.label(for: 170, locale: en), "170")
        XCTAssertEqual(weight.label(for: 68, locale: en), "68")
        XCTAssertEqual(DSRulerPickerLogic(bounds: 0...10, step: 0.25, spacing: 10).label(for: 2.5, locale: en), "2.5")
    }

    func testVoiceOverReadsAndStepsOneNotch() {
        XCTAssertEqual(height.scale.accessibilityValue(170, locale: en), "170")
        XCTAssertEqual(weight.scale.accessibilityValue(68.4, locale: en), "68.4")
        XCTAssertEqual(height.scale.adjusted(170, direction: 1), 171)
        XCTAssertEqual(weight.scale.adjusted(68.4, direction: -1), 68.3, accuracy: 1e-9)
        XCTAssertEqual(height.scale.adjusted(220, direction: 1), 220)
    }

    // MARK: - Haptics

    func testEachNewNotchTicksAndTheEndsDetent() {
        var feedback = DSRulerPickerFeedback()
        feedback.begin(notch: 170, atBound: false)
        XCTAssertNil(feedback.haptic(for: 170, atBound: false), "Grabbing the tape is silent.")
        XCTAssertEqual(feedback.haptic(for: 171, atBound: false), .selection)
        XCTAssertNil(feedback.haptic(for: 171, atBound: false), "Same notch, no second tick.")
        XCTAssertEqual(feedback.haptic(for: 220, atBound: true), .rigid, "The end wins over the tick.")
        XCTAssertNil(feedback.haptic(for: 220, atBound: true), "Pulling past the end is silent.")
        XCTAssertEqual(feedback.haptic(for: 219, atBound: false), .selection)
        XCTAssertEqual(feedback.haptic(for: 220, atBound: true), .rigid, "Arriving again fires again.")
        feedback.reset()
        XCTAssertNil(feedback.lastNotch)
        XCTAssertFalse(feedback.atBound)
    }

    func testGrabbingAtAnEndIsSilent() {
        var feedback = DSRulerPickerFeedback()
        feedback.begin(notch: 120, atBound: true)
        XCTAssertNil(feedback.haptic(for: 120, atBound: true))
        XCTAssertEqual(feedback.haptic(for: 121, atBound: false), .selection)
    }

    // MARK: - Rendering

    func testItRendersOnABackdrop() {
        let view = DSRulerPicker(value: .constant(170), in: 120...220, accessibilityLabel: "Height")
            .frame(width: 320)
            .padding(DSSpacing.md)
            .dsBackdrop()
            .dsTheme(DSTheme())
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        #if canImport(UIKit)
        XCTAssertNotNil(renderer.uiImage)
        #elseif canImport(AppKit)
        XCTAssertNotNil(renderer.nsImage)
        #endif
    }
}
