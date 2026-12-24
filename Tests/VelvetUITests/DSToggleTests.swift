import XCTest
import SwiftUI
@testable import VelvetUI

/// Pins `DSToggle`'s rules: the documented track sizes, a knob that sits flush
/// against either inset, the 44 pt touch area around the small and medium
/// switches (and a labelled row), the spoken value and the Reduce Motion path.
/// Doc snippets for DSToggle live in `DocSnippetsInputsTests`.
final class DSToggleTests: XCTestCase {
    private let sizes: [DSToggleSize] = [.small, .medium]

    // MARK: - Track and knob

    func testSizesMatchTheirDocumentedTracks() {
        XCTAssertEqual(DSToggleSize.small.trackWidth, 42)
        XCTAssertEqual(DSToggleSize.small.trackHeight, 26)
        XCTAssertEqual(DSToggleSize.medium.trackWidth, 51)
        XCTAssertEqual(DSToggleSize.medium.trackHeight, 31)
    }

    func testKnobFillsTheTrackHeightLessItsInsets() {
        for size in sizes {
            XCTAssertEqual(size.knobSize, size.trackHeight - size.inset * 2, accuracy: 0.001)
            XCTAssertGreaterThan(size.knobSize, 0)
        }
    }

    func testKnobSitsFlushAgainstEitherInset() {
        for size in sizes {
            let half = size.knobSize / 2
            let on = size.trackWidth / 2 + DSToggleLogic.knobOffset(isOn: true, size: size)
            let off = size.trackWidth / 2 + DSToggleLogic.knobOffset(isOn: false, size: size)
            XCTAssertEqual(on + half, size.trackWidth - size.inset, accuracy: 0.001, "\(size) on")
            XCTAssertEqual(off - half, size.inset, accuracy: 0.001, "\(size) off")
        }
    }

    func testOffsetsMirrorAroundTheCentre() {
        for size in sizes {
            XCTAssertEqual(
                DSToggleLogic.knobOffset(isOn: true, size: size),
                -DSToggleLogic.knobOffset(isOn: false, size: size),
                accuracy: 0.001
            )
        }
    }

    // MARK: - Touch area

    func testMinimumHitTargetIs44() {
        XCTAssertEqual(DSToggleLogic.minimumHitTarget, 44)
    }

    func testBareSwitchesReach44OnBothAxes() {
        for size in sizes {
            let track = CGRect(x: 0, y: 0, width: size.trackWidth, height: size.trackHeight)
            let hit = DSToggleLogic.hitRect(around: track)
            XCTAssertGreaterThanOrEqual(hit.width, 44, "\(size)")
            XCTAssertGreaterThanOrEqual(hit.height, 44, "\(size)")
            XCTAssertEqual(hit.midX, track.midX, accuracy: 0.001, "\(size) stays centred")
            XCTAssertEqual(hit.midY, track.midY, accuracy: 0.001, "\(size) stays centred")
        }
    }

    func testSmallSwitchGrowsNinePointsAboveAndBelow() {
        // 26 pt tall: 9 pt on each side; 42 pt wide: 1 pt on each side.
        let hit = DSToggleLogic.hitRect(around: CGRect(x: 0, y: 0, width: 42, height: 26))
        XCTAssertEqual(hit, CGRect(x: -1, y: -9, width: 44, height: 44))
    }

    func testLargeAreasAreLeftAlone() {
        // A labelled row is wider than 44 pt and a tall row needs no reach.
        let row = CGRect(x: 0, y: 0, width: 320, height: 48)
        XCTAssertEqual(DSToggleLogic.hitRect(around: row), row)
        XCTAssertEqual(DSToggleLogic.hitSlop(for: 44), 0)
        XCTAssertEqual(DSToggleLogic.hitSlop(for: 100), 0)
    }

    func testLabelledRowOnlyGrowsVertically() {
        // A medium row: as wide as its container, as tall as the 31 pt track.
        let row = CGRect(x: 0, y: 0, width: 320, height: 31)
        let hit = DSToggleLogic.hitRect(around: row)
        XCTAssertEqual(hit.width, 320)
        XCTAssertEqual(hit.height, 44, accuracy: 0.001)
    }

    func testNonFiniteLengthsAddNoReach() {
        XCTAssertEqual(DSToggleLogic.hitSlop(for: .nan), 0)
        XCTAssertEqual(DSToggleLogic.hitSlop(for: .infinity), 0)
    }

    func testHitAreaShapeUsesTheSameRect() {
        let rect = CGRect(x: 10, y: 20, width: 42, height: 26)
        let path = DSToggleHitArea().path(in: rect)
        XCTAssertEqual(path.boundingRect, DSToggleLogic.hitRect(around: rect))
    }

    // MARK: - VoiceOver

    func testValueReadsOnOrOff() {
        XCTAssertEqual(DSToggleLogic.accessibilityValue(isOn: true), "On")
        XCTAssertEqual(DSToggleLogic.accessibilityValue(isOn: false), "Off")
        XCTAssertEqual(DSToggle.accessibilityValue(isOn: true), "On")
    }

    // MARK: - Motion

    func testKnobSpringsUnlessReduceMotion() {
        XCTAssertEqual(DSToggleLogic.animation(reduceMotion: false), DSAnimation.springSnappy)
        XCTAssertEqual(DSToggleLogic.animation(reduceMotion: true), DSAnimation.fast)
    }
}
