import XCTest
import SwiftUI
@testable import VelvetUI

/// The pure parts of `.dsToast`: value identity, the flick maths, and the
/// auto-dismiss wait. The modifier itself is SwiftUI plumbing over these.
final class DSToastTests: XCTestCase {

    // MARK: - Value

    /// Two toasts with identical text are still two presentations, so assigning
    /// the binding again always re-presents (and restarts the timer).
    func testValuesAreDistinctPerPresentation() {
        let a = DSToastValue("Saved", type: .success)
        let b = DSToastValue("Saved", type: .success)
        XCTAssertNotEqual(a, b)
        XCTAssertNotEqual(a.id, b.id)
        XCTAssertEqual(a, a)
    }

    func testDefaults() {
        let value = DSToastValue("Hello")
        XCTAssertEqual(value.type, .info)
        XCTAssertEqual(value.duration, 2.5)
        XCTAssertTrue(value.autoDismisses)
    }

    /// Zero, negative and non-finite durations pin the toast until it is cleared.
    func testNonPositiveOrInfiniteDurationIsSticky() {
        XCTAssertFalse(DSToastValue("a", duration: 0).autoDismisses)
        XCTAssertFalse(DSToastValue("a", duration: -1).autoDismisses)
        XCTAssertFalse(DSToastValue("a", duration: .infinity).autoDismisses)
        XCTAssertFalse(DSToastValue("a", duration: .nan).autoDismisses)
        XCTAssertTrue(DSToastValue("a", duration: 0.1).autoDismisses)
    }

    func testEveryTypeHasAHaptic() {
        // The presenter fires `type.haptic` on present; keep the mapping total.
        XCTAssertEqual(DSToastType.success.haptic, .success)
        XCTAssertEqual(DSToastType.error.haptic, .error)
        XCTAssertEqual(DSToastType.warning.haptic, .warning)
        XCTAssertEqual(DSToastType.info.haptic, .light)
    }

    // MARK: - Drag

    func testOutwardDirectionFollowsTheEdge() {
        XCTAssertGreaterThan(DSToastLogic.outward(-10, edge: .top), 0, "up is out for a top toast")
        XCTAssertLessThan(DSToastLogic.outward(10, edge: .top), 0)
        XCTAssertGreaterThan(DSToastLogic.outward(10, edge: .bottom), 0, "down is out for a bottom toast")
        XCTAssertLessThan(DSToastLogic.outward(-10, edge: .bottom), 0)
    }

    func testToastFollowsTheFingerTowardItsEdge() {
        XCTAssertEqual(DSToastLogic.dragOffset(translation: -30, edge: .top), -30)
        XCTAssertEqual(DSToastLogic.dragOffset(translation: 30, edge: .bottom), 30)
    }

    func testToastResistsBeingDraggedIntoTheScreen() {
        let top = DSToastLogic.dragOffset(translation: 50, edge: .top)
        XCTAssertEqual(top, 50 * DSToastLogic.inwardResistance)
        XCTAssertLessThan(abs(top), 50)
        let bottom = DSToastLogic.dragOffset(translation: -50, edge: .bottom)
        XCTAssertEqual(bottom, -50 * DSToastLogic.inwardResistance)
        XCTAssertGreaterThan(DSToastLogic.inwardResistance, 0)
        XCTAssertLessThan(DSToastLogic.inwardResistance, 1)
    }

    func testReleasePastTheThresholdDismisses() {
        let d = DSToastLogic.dismissDistance
        XCTAssertTrue(DSToastLogic.shouldDismiss(translation: -(d + 1), predictedEnd: -(d + 1), edge: .top))
        XCTAssertTrue(DSToastLogic.shouldDismiss(translation: d + 1, predictedEnd: d + 1, edge: .bottom))
    }

    func testShortSlowDragSnapsBack() {
        let d = DSToastLogic.dismissDistance
        XCTAssertFalse(DSToastLogic.shouldDismiss(translation: -(d - 1), predictedEnd: -(d - 1), edge: .top))
        XCTAssertFalse(DSToastLogic.shouldDismiss(translation: d - 1, predictedEnd: d - 1, edge: .bottom))
        XCTAssertFalse(DSToastLogic.shouldDismiss(translation: 0, predictedEnd: 0, edge: .top))
    }

    /// A drag toward the screen never dismisses, however far it is projected.
    func testInwardDragNeverDismisses() {
        XCTAssertFalse(DSToastLogic.shouldDismiss(translation: 200, predictedEnd: 600, edge: .top))
        XCTAssertFalse(DSToastLogic.shouldDismiss(translation: -200, predictedEnd: -600, edge: .bottom))
    }

    /// A quick flick travels little but projects far: it still dismisses.
    func testFastFlickDismissesEvenWhenShort() {
        let short = DSToastLogic.dismissDistance / 2
        let far = DSToastLogic.projectedDismissDistance + 1
        XCTAssertTrue(DSToastLogic.shouldDismiss(translation: -short, predictedEnd: -far, edge: .top))
        XCTAssertTrue(DSToastLogic.shouldDismiss(translation: short, predictedEnd: far, edge: .bottom))
    }

    // MARK: - Action

    func testNoActionByDefault() {
        let value = DSToastValue("Hello")
        XCTAssertNil(value.actionTitle)
        XCTAssertNil(value.action)
        XCTAssertNil(value.visibleActionTitle)
    }

    /// The button needs both a title and something to run.
    func testActionButtonNeedsATitleAndAClosure() {
        XCTAssertEqual(DSToastValue("Deleted", actionTitle: "Undo") {}.visibleActionTitle, "Undo")
        XCTAssertNil(DSToastValue("Deleted", actionTitle: "Undo").visibleActionTitle, "no closure")
        XCTAssertNil(DSToastValue("Deleted") {}.visibleActionTitle, "no title")
        XCTAssertNil(DSToastValue("Deleted", actionTitle: "") {}.visibleActionTitle, "empty title")
        XCTAssertNil(DSToastValue("Deleted", actionTitle: " \n ") {}.visibleActionTitle, "blank title")
        XCTAssertEqual(DSToastActionLogic.visibleActionTitle("  Undo ", hasAction: true), "Undo", "trimmed")
    }

    @MainActor
    func testActionRunsTheClosure() {
        var runs = 0
        let value = DSToastValue("Deleted", actionTitle: "Undo") { runs += 1 }
        value.action?()
        XCTAssertEqual(runs, 1)
    }

    /// An action doesn't change identity: equality stays per-presentation.
    func testActionDoesNotAffectIdentity() {
        let a = DSToastValue("Deleted", actionTitle: "Undo") {}
        var b = a
        b.actionTitle = "Restore"
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, DSToastValue("Deleted", actionTitle: "Undo") {})
    }

    // MARK: - Dismiss delay

    func testPlainToastWaitsItsDuration() {
        XCTAssertEqual(DSToastLogic.dismissDelay(for: DSToastValue("a"), voiceOverRunning: false), 2.5)
        XCTAssertEqual(DSToastLogic.dismissDelay(for: DSToastValue("a", duration: 1), voiceOverRunning: true), 1,
                       "VoiceOver doesn't pin a toast without an action")
    }

    func testStickyToastNeverDismissesItself() {
        XCTAssertNil(DSToastLogic.dismissDelay(for: DSToastValue("a", duration: 0), voiceOverRunning: false))
        XCTAssertNil(DSToastLogic.dismissDelay(for: DSToastValue("a", duration: .nan) {}, voiceOverRunning: false))
        XCTAssertNil(DSToastLogic.dismissDelay(
            for: DSToastValue("a", duration: 0, actionTitle: "Undo") {}, voiceOverRunning: false
        ))
    }

    /// Long enough to read the message and reach the button.
    func testActionToastStaysAtLeastTheMinimum() {
        let min = DSToastLogic.actionMinimumDuration
        XCTAssertGreaterThanOrEqual(min, 4)
        let short = DSToastValue("Deleted", duration: 1, actionTitle: "Undo") {}
        XCTAssertEqual(DSToastLogic.dismissDelay(for: short, voiceOverRunning: false), min)
        let long = DSToastValue("Deleted", duration: min + 5, actionTitle: "Undo") {}
        XCTAssertEqual(DSToastLogic.dismissDelay(for: long, voiceOverRunning: false), min + 5)
    }

    /// A title with no closure (or a blank title) shows no button, so the
    /// toast keeps its own duration.
    func testUnusableActionKeepsTheDuration() {
        let noClosure = DSToastValue("a", duration: 1, actionTitle: "Undo")
        XCTAssertEqual(DSToastLogic.dismissDelay(for: noClosure, voiceOverRunning: true), 1)
        let blank = DSToastValue("a", duration: 1, actionTitle: " ") {}
        XCTAssertEqual(DSToastLogic.dismissDelay(for: blank, voiceOverRunning: true), 1)
    }

    /// Reaching the button takes VoiceOver swipes; a timer would race them.
    func testActionToastWaitsForVoiceOver() {
        let value = DSToastValue("Deleted", actionTitle: "Undo") {}
        XCTAssertNil(DSToastLogic.dismissDelay(for: value, voiceOverRunning: true))
    }

    // MARK: - After the action

    func testActionToastIsClearedAfterItsAction() {
        let value = DSToastValue("Deleted", actionTitle: "Undo") {}
        XCTAssertTrue(DSToastLogic.shouldClearAfterAction(presentedID: value.id, current: value))
    }

    /// An Undo that confirms with "Restored" keeps the confirmation on screen.
    func testToastPresentedByTheActionSurvives() {
        let value = DSToastValue("Deleted", actionTitle: "Undo") {}
        let restored = DSToastValue("Restored", type: .success)
        XCTAssertFalse(DSToastLogic.shouldClearAfterAction(presentedID: value.id, current: restored))
        XCTAssertFalse(DSToastLogic.shouldClearAfterAction(presentedID: value.id, current: nil))
    }

    // MARK: - Action touch area

    func testActionHitAreaReaches44Points() {
        let rect = CGRect(x: 100, y: 10, width: 48, height: 24)
        let hit = DSToastActionLogic.actionHitRect(around: rect)
        XCTAssertEqual(DSToastActionLogic.actionMinimumHitTarget, 44)
        XCTAssertEqual(hit.height, 44)
        XCTAssertEqual(hit.width, 48, "already wide enough")
        XCTAssertEqual(hit.midX, rect.midX)
        XCTAssertEqual(hit.midY, rect.midY)
    }

    func testActionHitAreaNeverShrinksOrBreaks() {
        let big = CGRect(x: 0, y: 0, width: 80, height: 60)
        XCTAssertEqual(DSToastActionLogic.actionHitRect(around: big), big)
        let narrow = CGRect(x: 0, y: 0, width: 20, height: 20)
        XCTAssertEqual(DSToastActionLogic.actionHitRect(around: narrow).size, CGSize(width: 44, height: 44))
    }

    // MARK: - Auto-dismiss wait

    func testWaitCompletesWhenNotCancelled() async {
        let completed = await DSToastLogic.wait(0.02)
        XCTAssertTrue(completed)
    }

    /// The contract the modifier relies on: a replacement or a manual dismissal
    /// cancels the pending `.task`, and a cancelled wait must report `false`, so the
    /// timer can never clear a toast it no longer owns.
    func testCancelledWaitNeverReportsCompletion() async {
        let timer = Task { await DSToastLogic.wait(30) }
        try? await Task.sleep(for: .milliseconds(20))
        timer.cancel()
        let completed = await timer.value
        XCTAssertFalse(completed)
    }

    func testWaitAlreadyCancelledReturnsFalseImmediately() async {
        let timer = Task { () -> Bool in
            withUnsafeCurrentTask { $0?.cancel() }
            return await DSToastLogic.wait(30)
        }
        let completed = await timer.value
        XCTAssertFalse(completed)
    }
}
