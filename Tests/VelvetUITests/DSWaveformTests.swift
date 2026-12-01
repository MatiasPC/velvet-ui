import XCTest
import SwiftUI
@testable import VelvetUI

// Every code snippet on docs/components/DSWaveform.md lives here verbatim,
// so a drifting API breaks the build instead of the docs.
enum DocSnippetsWaveform {
    struct VoiceMessageRow: View {
        let samples: [Double]          // loudness over the clip, oldest first
        @State private var progress = 0.0

        var body: some View {
            DSCard {
                HStack(spacing: DSSpacing.sm) {
                    DSIconButton(icon: "play.fill", accessibilityLabel: "Play") { }
                    DSWaveform(samples, progress: $progress, duration: 42,
                               accessibilityLabel: "Voice message") { position in
                        seek(to: position * 42)
                    }
                    Text(Duration.seconds(progress * 42).formatted(.time(pattern: .minuteSecond)))
                        .ds(.numeric)
                }
            }
        }

        private func seek(to seconds: Double) { /* player.seek(to: seconds) */ }
    }

    struct WaveformVariantsDemo: View {
        let samples: [Double]
        @State private var progress = 0.25

        var body: some View {
            VStack(spacing: DSSpacing.lg) {
                // No duration: VoiceOver reads a percentage.
                DSWaveform(samples, progress: $progress)
                // Your own colour for the played part and the playhead.
                DSWaveform(samples, progress: $progress, accent: DSColors.secondary,
                           accessibilityLabel: "Episode")
                // Dimmed and inert.
                DSWaveform(samples, progress: $progress).disabled(true)
            }
        }
    }
}

/// The rules behind `DSWaveform`: samples to bars, touch to position, the
/// loupe, the spoken value, the VoiceOver step and the haptic beat. All of it
/// lives in `DSWaveformLogic` and `DSWaveformFeedback`, which hold no view state.
@MainActor
final class DSWaveformTests: XCTestCase {

    // MARK: - Bar count

    func testBarsFillTheWidthAtTheirPitch() {
        // 4 pt bars, 2 pt apart: n bars need 6n − 2 points.
        XCTAssertEqual(DSWaveformLogic.barCount(width: 298, barWidth: 4, gap: 2), 50)
        XCTAssertEqual(DSWaveformLogic.barCount(width: 297, barWidth: 4, gap: 2), 49)
        XCTAssertEqual(DSWaveformLogic.barCount(width: 4, barWidth: 4, gap: 2), 1)
    }

    func testNoBarsUntilThereIsRoom() {
        XCTAssertEqual(DSWaveformLogic.barCount(width: 0, barWidth: 4, gap: 2), 0)
        XCTAssertEqual(DSWaveformLogic.barCount(width: 3, barWidth: 4, gap: 2), 0)
        XCTAssertEqual(DSWaveformLogic.barCount(width: .nan, barWidth: 4, gap: 2), 0)
        XCTAssertEqual(DSWaveformLogic.barCount(width: .infinity, barWidth: 4, gap: 2), 0)
        XCTAssertEqual(DSWaveformLogic.barCount(width: 1e9, barWidth: 4, gap: 2), DSWaveformLogic.maxBars)
    }

    // MARK: - Levels

    func testEachBarTakesThePeakOfItsShare() {
        let samples: [Double] = [0.1, 0.5, 0.2, 1.0, 0.0, 0.25]
        XCTAssertEqual(DSWaveformLogic.levels(from: samples, count: 3), [0.5, 1.0, 0.25])
        XCTAssertEqual(DSWaveformLogic.levels(from: samples, count: 1), [1.0])
    }

    func testLevelsAreRelativeToTheLoudestSample() {
        let levels = DSWaveformLogic.levels(from: [2, 4, 8], count: 3)
        XCTAssertEqual(levels, [0.25, 0.5, 1])
        XCTAssertEqual(levels.max(), 1)
    }

    func testNegativeSamplesCountByTheirSize() {
        XCTAssertEqual(DSWaveformLogic.levels(from: [-1, 0.5], count: 2), [1, 0.5])
    }

    func testNonFiniteSamplesAreSilence() {
        XCTAssertEqual(DSWaveformLogic.levels(from: [.nan, 1, .infinity, -.infinity], count: 4), [0, 1, 0, 0])
    }

    func testFewerSamplesThanBarsAreStretched() {
        XCTAssertEqual(DSWaveformLogic.levels(from: [0.5, 1], count: 4), [0.5, 0.5, 1, 1])
        XCTAssertEqual(DSWaveformLogic.levels(from: [1], count: 3), [1, 1, 1])
    }

    func testSilenceOrNothingIsAFlatRow() {
        XCTAssertEqual(DSWaveformLogic.levels(from: [], count: 4), [0, 0, 0, 0])
        XCTAssertEqual(DSWaveformLogic.levels(from: [0, 0, 0], count: 2), [0, 0])
        XCTAssertEqual(DSWaveformLogic.levels(from: [1, 2], count: 0), [])
        XCTAssertEqual(DSWaveformLogic.levels(from: [1, 2], count: -3), [])
    }

    func testEveryBarIsCoveredAndInRange() {
        let samples = (0..<997).map { sin(Double($0) / 7) }
        for count in [1, 7, 50, 333, 997, 1_500] {
            let levels = DSWaveformLogic.levels(from: samples, count: count)
            XCTAssertEqual(levels.count, min(count, DSWaveformLogic.maxBars))
            XCTAssertTrue(levels.allSatisfy { (0...1).contains($0) })
        }
    }

    // MARK: - Bar height

    func testBarsRunFromADotToTheFullHeight() {
        XCTAssertEqual(DSWaveformLogic.barHeight(level: 0, maxHeight: 36, minHeight: 4), 4)
        XCTAssertEqual(DSWaveformLogic.barHeight(level: 1, maxHeight: 36, minHeight: 4), 36)
        XCTAssertEqual(DSWaveformLogic.barHeight(level: 0.5, maxHeight: 36, minHeight: 4), 20)
        XCTAssertEqual(DSWaveformLogic.barHeight(level: 7, maxHeight: 36, minHeight: 4), 36, "Levels clamp.")
        XCTAssertEqual(DSWaveformLogic.barHeight(level: .nan, maxHeight: 36, minHeight: 4), 4)
    }

    func testTheEntranceGrowsFromDots() {
        XCTAssertEqual(DSWaveformLogic.barHeight(level: 1, maxHeight: 36, minHeight: 4, grow: 0), 4)
        XCTAssertEqual(DSWaveformLogic.barHeight(level: 1, maxHeight: 36, minHeight: 4, grow: 0.5), 20)
    }

    func testTheLoupeLiftsAndStaysInsideTheRow() {
        let lifted = DSWaveformLogic.barHeight(level: 1, maxHeight: 36, minHeight: 4, swell: 1)
        XCTAssertEqual(lifted, CGFloat(36 * (1 + DSWaveformLogic.maxSwell)), accuracy: 1e-9)
        // The row reserves exactly that headroom: 48 / 1.3 is the resting maximum.
        let rowHeight: CGFloat = 48
        let restingMax = rowHeight / CGFloat(1 + DSWaveformLogic.maxSwell)
        XCTAssertEqual(DSWaveformLogic.barHeight(level: 1, maxHeight: restingMax, minHeight: 4, swell: 1), rowHeight, accuracy: 1e-9)
    }

    func testTheLoupeEasesOutFromTheFinger() {
        XCTAssertEqual(DSWaveformLogic.swell(distance: 0, radius: 40), 1)
        XCTAssertEqual(DSWaveformLogic.swell(distance: 20, radius: 40), 0.5, accuracy: 1e-9)
        XCTAssertEqual(DSWaveformLogic.swell(distance: -20, radius: 40), 0.5, accuracy: 1e-9)
        XCTAssertEqual(DSWaveformLogic.swell(distance: 40, radius: 40), 0)
        XCTAssertEqual(DSWaveformLogic.swell(distance: 400, radius: 40), 0)
        XCTAssertEqual(DSWaveformLogic.swell(distance: 10, radius: 0), 0)
        XCTAssertEqual(DSWaveformLogic.swell(distance: .nan, radius: 40), 0)
        XCTAssertGreaterThan(DSWaveformLogic.swell(distance: 10, radius: 40), DSWaveformLogic.swell(distance: 30, radius: 40))
    }

    // MARK: - Position

    func testATouchMapsAcrossTheWidth() {
        XCTAssertEqual(DSWaveformLogic.progress(atX: 0, width: 300), 0)
        XCTAssertEqual(DSWaveformLogic.progress(atX: 150, width: 300), 0.5)
        XCTAssertEqual(DSWaveformLogic.progress(atX: 300, width: 300), 1)
        XCTAssertEqual(DSWaveformLogic.progress(atX: -40, width: 300), 0, "Past the start holds at the start.")
        XCTAssertEqual(DSWaveformLogic.progress(atX: 900, width: 300), 1, "Past the end holds at the end.")
        XCTAssertNil(DSWaveformLogic.progress(atX: 10, width: 0))
        XCTAssertNil(DSWaveformLogic.progress(atX: .nan, width: 300))
    }

    func testProgressClamps() {
        XCTAssertEqual(DSWaveformLogic.clamped(-1), 0)
        XCTAssertEqual(DSWaveformLogic.clamped(0.3), 0.3)
        XCTAssertEqual(DSWaveformLogic.clamped(4), 1)
        XCTAssertEqual(DSWaveformLogic.clamped(.nan), 0)
        XCTAssertEqual(DSWaveformLogic.clamped(.infinity), 1)
    }

    // MARK: - VoiceOver

    func testTheClockReading() {
        XCTAssertEqual(DSWaveformLogic.timeString(0), "0:00")
        XCTAssertEqual(DSWaveformLogic.timeString(7), "0:07")
        XCTAssertEqual(DSWaveformLogic.timeString(20.6), "0:21", "Rounds to the nearest second.")
        XCTAssertEqual(DSWaveformLogic.timeString(125), "2:05")
        XCTAssertEqual(DSWaveformLogic.timeString(3_729), "1:02:09")
        XCTAssertEqual(DSWaveformLogic.timeString(-5), "0:00")
        XCTAssertEqual(DSWaveformLogic.timeString(.nan), "0:00")
    }

    func testItReadsTheTimeOrAPercentage() {
        XCTAssertEqual(DSWaveformLogic.accessibilityValue(progress: 0.5, duration: 42), "0:21 of 0:42")
        XCTAssertEqual(DSWaveformLogic.accessibilityValue(progress: 0, duration: 42), "0:00 of 0:42")
        XCTAssertEqual(DSWaveformLogic.accessibilityValue(progress: 2, duration: 42), "0:42 of 0:42")
        XCTAssertEqual(DSWaveformLogic.accessibilityValue(progress: 0.25, duration: nil), "25 percent")
        XCTAssertEqual(DSWaveformLogic.accessibilityValue(progress: 0.25, duration: 0), "25 percent")
        XCTAssertEqual(DSWaveformLogic.accessibilityValue(progress: 0.25, duration: .nan), "25 percent")
    }

    func testAVoiceOverSwipeMovesATenthInWholeSeconds() {
        // 42 s: a tenth is 4.2 s, so 4 s a swipe.
        XCTAssertEqual(DSWaveformLogic.adjusted(1, direction: -1, duration: 42) * 42, 38, accuracy: 1e-9)
        XCTAssertEqual(DSWaveformLogic.adjusted(0, direction: 1, duration: 42) * 42, 4, accuracy: 1e-9)
        // Long clips cap at 5 s, short ones floor at 1 s.
        XCTAssertEqual(DSWaveformLogic.adjusted(0.5, direction: 1, duration: 3_600) * 3_600, 1_805, accuracy: 1e-6)
        XCTAssertEqual(DSWaveformLogic.adjusted(0, direction: 1, duration: 6) * 6, 1, accuracy: 1e-9)
        // Without a duration, 5%.
        XCTAssertEqual(DSWaveformLogic.adjusted(0.5, direction: 1, duration: nil), 0.55, accuracy: 1e-9)
    }

    func testAVoiceOverSwipeHoldsAtTheEnds() {
        XCTAssertEqual(DSWaveformLogic.adjusted(0.99, direction: 1, duration: 42), 1)
        XCTAssertEqual(DSWaveformLogic.adjusted(0, direction: -1, duration: 42), 0)
        XCTAssertEqual(DSWaveformLogic.adjusted(0.02, direction: -1, duration: nil), 0)
    }

    // MARK: - Haptics

    func testCatchingThePlayheadTicksAndTheEndsDetent() {
        var feedback = DSWaveformFeedback()
        XCTAssertEqual(feedback.begin(at: 0.4), .selection)
        XCTAssertNil(feedback.haptic(for: 0.6), "Scrubbing in the middle is silent.")
        XCTAssertEqual(feedback.haptic(for: 1), .rigid)
        XCTAssertNil(feedback.haptic(for: 1), "Pushing past the end is silent.")
        XCTAssertNil(feedback.haptic(for: 0.5))
        XCTAssertEqual(feedback.haptic(for: 0), .rigid, "Arriving at the other end fires again.")
        feedback.reset()
        XCTAssertFalse(feedback.atEnd)
    }

    func testCatchingItAtAnEndDoesNotDetent() {
        var feedback = DSWaveformFeedback()
        XCTAssertEqual(feedback.begin(at: 0), .selection)
        XCTAssertNil(feedback.haptic(for: 0), "Already there: no detent on top of the tick.")
        XCTAssertNil(feedback.haptic(for: 0.2))
    }

    // MARK: - Rendering

    func testItRendersOnABackdrop() {
        let samples = (0..<120).map { abs(sin(Double($0) / 5)) }
        let view = DSWaveform(samples, progress: .constant(0.4), duration: 42, accessibilityLabel: "Voice message")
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
