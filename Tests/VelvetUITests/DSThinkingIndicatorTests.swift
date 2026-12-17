import XCTest
import SwiftUI
@testable import VelvetUI

// The docs page's snippet (`ThinkingDemo`) already lives verbatim in
// `DocSnippetsDisplay`, so this file pins the phrase schedule only.
@MainActor
final class DSThinkingIndicatorTests: XCTestCase {
    private typealias S = DSThinkingSchedule

    // MARK: Cadence

    func testCadenceIsTheIntervalWhenThereIsSomethingToCycle() {
        XCTAssertEqual(S.cadence(interval: 2.6, phraseCount: 3), 2.6)
        XCTAssertEqual(S.cadence(interval: 1, phraseCount: 2), 1)
    }

    func testFewerThanTwoPhrasesNeverCycle() {
        XCTAssertNil(S.cadence(interval: 2.6, phraseCount: 1))
        XCTAssertNil(S.cadence(interval: 2.6, phraseCount: 0))
    }

    func testAnIntervalThatCantDriveATimelineDisablesCycling() {
        XCTAssertNil(S.cadence(interval: 0, phraseCount: 3))
        XCTAssertNil(S.cadence(interval: -1, phraseCount: 3))
        XCTAssertNil(S.cadence(interval: .nan, phraseCount: 3))
        XCTAssertNil(S.cadence(interval: .infinity, phraseCount: 3))
        XCTAssertNil(S.cadence(interval: -.infinity, phraseCount: 3))
    }

    func testATinyIntervalIsRaisedToTheMinimum() {
        XCTAssertEqual(S.cadence(interval: 0.01, phraseCount: 3), S.minimumInterval)
        XCTAssertEqual(S.cadence(interval: .leastNonzeroMagnitude, phraseCount: 3), S.minimumInterval)
    }

    // MARK: Index

    func testPhrasesAdvanceOncePerCadenceAndLoop() {
        let indices = stride(from: 0.0, to: 8.0, by: 1.0).map {
            S.phraseIndex(at: $0 + 0.5, cadence: 1, phraseCount: 3)
        }
        XCTAssertEqual(indices, [0, 1, 2, 0, 1, 2, 0, 1])
    }

    func testAPhraseChangesExactlyOnTheBoundary() {
        XCTAssertEqual(S.phraseIndex(at: 0, cadence: 2.6, phraseCount: 3), 0)
        XCTAssertEqual(S.phraseIndex(at: 2.599, cadence: 2.6, phraseCount: 3), 0)
        XCTAssertEqual(S.phraseIndex(at: 2.6, cadence: 2.6, phraseCount: 3), 1)
    }

    func testAMinimumCadenceNeverSkipsAPhrase() {
        // The timeline ticks at the clamped cadence; deriving the index from the
        // same cadence means consecutive ticks show consecutive phrases.
        let cadence = S.cadence(interval: 0.01, phraseCount: 4)!
        let indices = (0..<8).map { S.phraseIndex(at: Double($0) * cadence + cadence / 2, cadence: cadence, phraseCount: 4) }
        XCTAssertEqual(indices, [0, 1, 2, 3, 0, 1, 2, 3])
    }

    func testTimeBeforeTheStartShowsTheFirstPhrase() {
        XCTAssertEqual(S.phraseIndex(at: -5, cadence: 1, phraseCount: 3), 0)
        XCTAssertEqual(S.phraseIndex(at: .nan, cadence: 1, phraseCount: 3), 0)
    }

    func testAVeryLongRunStaysInRange() {
        let index = S.phraseIndex(at: 1e15, cadence: 0.1, phraseCount: 7)
        XCTAssertTrue((0..<7).contains(index))
        XCTAssertEqual(S.phraseIndex(at: .infinity, cadence: 1, phraseCount: 3), 0)
    }

    func testDegenerateInputsShowTheFirstPhrase() {
        XCTAssertEqual(S.phraseIndex(at: 10, cadence: 1, phraseCount: 1), 0)
        XCTAssertEqual(S.phraseIndex(at: 10, cadence: 1, phraseCount: 0), 0)
        XCTAssertEqual(S.phraseIndex(at: 10, cadence: 0, phraseCount: 3), 0)
        XCTAssertEqual(S.phraseIndex(at: 10, cadence: .nan, phraseCount: 3), 0)
    }

    // MARK: View

    func testOddIntervalsStillBuildAView() {
        for interval: TimeInterval in [2.6, 0, -1, .nan, .infinity, 0.01] {
            _ = DSThinkingIndicator(interval: interval).body
        }
        _ = DSThinkingIndicator(phrases: []).body
        _ = DSThinkingIndicator(phrases: ["Thinking"]).body
    }
}
