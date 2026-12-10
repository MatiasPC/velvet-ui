import XCTest
import SwiftUI
@testable import VelvetUI
#if canImport(CoreHaptics)
import CoreHaptics
#endif

// Every snippet on docs/components/DSSurge.md lives here verbatim.
enum DocSnippetsSurge {
    struct SurgeOnboardingDemo: View {
        @DSThemed private var theme
        @State private var step = 0

        var body: some View {
            DSScreen(backdrop: true) {
                VStack(spacing: DSSpacing.xxl) {
                    Image(systemName: "sparkles")
                        .dsTextStyle(.largeTitle, color: theme.onAccent)
                        .padding(DSSpacing.xl)
                        .background(Circle().fill(theme.accent))
                        .dsSurge(.rise, trigger: step)
                    DSButton("Next") { step += 1 }
                }
            }
        }
    }

    struct SurgeHeartbeatDemo: View {
        @State private var beats = 0

        private let heartbeat = DSSurgeCurve(
            keyframes: [.init(0, 0), .init(0.08, 0.9), .init(0.18, 0.15), .init(0.26, 1), .init(0.4, 0.2), .init(1, 0)],
            duration: 1.8,
            sharpness: 0.18
        )

        var body: some View {
            DSButton("Beat") { beats += 1 }
                .dsSurge(heartbeat, trigger: beats, tint: DSColors.error)
        }
    }

    struct SurgeHoldDemo: View {
        var body: some View {
            DSHoldToConfirm("Hold to begin", icon: "sparkles", confirmedLabel: "Let's go", surge: .charge) {
                await startOnboarding()
            }
        }

        private func startOnboarding() async {}
    }
}

@MainActor
final class DSSurgeSnippetTests: XCTestCase {
    func testSnippetsInstantiate() {
        _ = DocSnippetsSurge.SurgeOnboardingDemo().body
        _ = DocSnippetsSurge.SurgeHeartbeatDemo().body
        _ = DocSnippetsSurge.SurgeHoldDemo().body
    }

    func testReduceMotionShortensTheSurgeButKeepsItsShape() {
        let played = dsSurgePlayedCurve(.rise, reduceMotion: true)
        XCTAssertEqual(played.duration, DSSurgeCurve.rise.duration * 0.6, accuracy: 1e-12)
        XCTAssertEqual(played.keyframes, DSSurgeCurve.rise.keyframes)
        XCTAssertEqual(dsSurgePlayedCurve(.rise, reduceMotion: false), .rise)
    }
}

// MARK: - Capsule geometry

final class DSSurgeCapsuleTests: XCTestCase {

    func testSquareHostIsACircle() {
        let capsule = DSSurgeCapsule(rect: CGRect(x: 10, y: 20, width: 80, height: 80))
        for step in 0..<64 {
            let (point, normal) = capsule.point(at: CGFloat(step) / 64)
            XCTAssertEqual(hypot(point.x - 50, point.y - 60), 40, accuracy: 1e-6)
            XCTAssertEqual(hypot(normal.dx, normal.dy), 1, accuracy: 1e-9)
            // The normal points away from the centre.
            XCTAssertGreaterThan((point.x - 50) * normal.dx + (point.y - 60) * normal.dy, 0)
        }
    }

    func testWidePillPointsLieOnTheOutlineAndSpreadEvenly() {
        let rect = CGRect(x: 0, y: 0, width: 300, height: 50)
        let capsule = DSSurgeCapsule(rect: rect)
        let samples = (0..<200).map { capsule.point(at: CGFloat($0) / 200) }
        for (point, normal) in samples {
            XCTAssertEqual(distanceToCapsule(point, rect), 0, accuracy: 1e-6)
            XCTAssertEqual(hypot(normal.dx, normal.dy), 1, accuracy: 1e-9)
        }
        // Arc-length parameterisation: consecutive samples are equally spaced.
        let step = capsule.perimeter / 200
        for (a, b) in zip(samples, samples.dropFirst()) {
            XCTAssertEqual(hypot(b.point.x - a.point.x, b.point.y - a.point.y), step, accuracy: 0.05)
        }
    }

    func testTallPillIsTheWidePillTurned() {
        let capsule = DSSurgeCapsule(rect: CGRect(x: 0, y: 0, width: 40, height: 200))
        for step in 0..<100 {
            let (point, _) = capsule.point(at: CGFloat(step) / 100)
            XCTAssertEqual(distanceToCapsule(point, CGRect(x: 0, y: 0, width: 40, height: 200)), 0, accuracy: 1e-6)
        }
    }

    /// Distance from `p` to the outline of the capsule inscribed in `rect`.
    private func distanceToCapsule(_ p: CGPoint, _ rect: CGRect) -> CGFloat {
        let r = min(rect.width, rect.height) / 2
        let half = abs(rect.width - rect.height) / 2
        let vertical = rect.height > rect.width
        let local = CGPoint(x: p.x - rect.midX, y: p.y - rect.midY)
        let (along, across) = vertical ? (local.y, local.x) : (local.x, local.y)
        let clamped = min(max(along, -half), half)
        return abs(hypot(along - clamped, across) - r)
    }
}

final class DSSurgeCurveTests: XCTestCase {

    // MARK: Keyframe sampling

    func testSamplingHitsEveryKeyframeExactly() {
        for (name, curve) in DSSurgeCurve.presets {
            for frame in curve.keyframes {
                XCTAssertEqual(curve.intensity(at: frame.progress), frame.intensity, accuracy: 1e-12, name)
            }
        }
    }

    func testSamplingIsLinearBetweenKeyframes() {
        let curve = DSSurgeCurve(keyframes: [.init(0, 0), .init(0.5, 1), .init(1, 0.2)], duration: 1)
        XCTAssertEqual(curve.intensity(at: 0.25), 0.5, accuracy: 1e-12)
        XCTAssertEqual(curve.intensity(at: 0.75), 0.6, accuracy: 1e-12)
    }

    func testSamplingClampsOutsideTheCurve() {
        let curve = DSSurgeCurve.rise
        XCTAssertEqual(curve.intensity(at: -3), curve.intensity(at: 0))
        XCTAssertEqual(curve.intensity(at: 7), curve.intensity(at: 1))
    }

    func testInitNormalizesKeyframes() {
        let curve = DSSurgeCurve(
            keyframes: [.init(0.8, 2), .init(0.2, -1)],
            duration: 0,
            sharpness: 0.9,
            popAt: 1.5
        )
        XCTAssertEqual(curve.keyframes, [.init(0, 0), .init(0.2, 0), .init(0.8, 1), .init(1, 1)])
        XCTAssertEqual(curve.duration, DSSurgeCurve.minimumDuration)
        XCTAssertEqual(curve.sharpness, DSSurgeCurve.sharpnessRange.upperBound)
        XCTAssertEqual(curve.popAt, 1)
        XCTAssertEqual(DSSurgeCurve(keyframes: [], duration: 1).intensity(at: 0.5), 0)
    }

    // MARK: Presets

    func testPresetsAreWellFormed() {
        for (name, curve) in DSSurgeCurve.presets {
            XCTAssertEqual(curve.keyframes.first?.progress, 0, name)
            XCTAssertEqual(curve.keyframes.last?.progress, 1, name)
            XCTAssertTrue(zip(curve.keyframes, curve.keyframes.dropFirst()).allSatisfy { $0.progress < $1.progress }, name)
            XCTAssertTrue(curve.keyframes.allSatisfy { (0...1).contains($0.intensity) }, name)
            XCTAssertTrue(DSSurgeCurve.sharpnessRange.contains(curve.sharpness), name)
            XCTAssertLessThanOrEqual(curve.keyframes.count, DSSurgeHapticPlan.maxControlPoints, name)
        }
    }

    func testRiseClimbsToFullAndPops() {
        let rise = DSSurgeCurve.rise
        XCTAssertEqual(rise.intensity(at: 0), 0, accuracy: 1e-12)
        XCTAssertEqual(rise.intensity(at: 1), 1, accuracy: 1e-12)
        XCTAssertTrue(isMonotonic(rise, increasing: true))
        XCTAssertEqual(rise.popAt, 1)
    }

    func testFallSinksToSilenceWithoutAPop() {
        let fall = DSSurgeCurve.fall
        XCTAssertEqual(fall.intensity(at: 0), 1, accuracy: 1e-12)
        XCTAssertEqual(fall.intensity(at: 1), 0, accuracy: 1e-12)
        XCTAssertTrue(isMonotonic(fall, increasing: false))
        XCTAssertNil(fall.popAt)
    }

    func testChargeHumsThenSwellsToFull() {
        let charge = DSSurgeCurve.charge
        XCTAssertTrue(isMonotonic(charge, increasing: true))
        XCTAssertEqual(charge.intensity(at: 1), 1, accuracy: 1e-12)
        // The hum is reached by the middle, well before the swell.
        XCTAssertGreaterThan(charge.intensity(at: 0.55), 0.75)
        XCTAssertLessThan(charge.intensity(at: 0.55), 0.85)
    }

    func testDirectionFollowsTheSlope() {
        XCTAssertTrue(DSSurgeCurve.rise.isBuilding(at: 0.5))
        XCTAssertFalse(DSSurgeCurve.fall.isBuilding(at: 0.5))
    }

    // MARK: Haptic ⇄ visual agreement

    func testHapticControlPointsAreTheKeyframes() {
        for (name, curve) in DSSurgeCurve.presets {
            let plan = DSSurgeHapticPlan(curve: curve)
            XCTAssertEqual(plan.flattened.count, curve.keyframes.count, name)
            for (point, frame) in zip(plan.flattened, curve.keyframes) {
                XCTAssertEqual(point.time, frame.progress * curve.duration, accuracy: 1e-12, name)
                XCTAssertEqual(point.value, frame.intensity, accuracy: 1e-12, name)
            }
            XCTAssertEqual(plan.duration, curve.duration, name)
            XCTAssertEqual(plan.sharpness, curve.sharpness, name)
        }
    }

    func testHapticCurveMatchesVisualCurveAtEveryInstant() {
        let custom = DSSurgeCurve(
            keyframes: (0...40).map { .init(Double($0) / 40, abs(sin(Double($0) / 6))) },
            duration: 2.2,
            popAt: 0.7
        )
        for (name, curve) in DSSurgeCurve.presets + [("custom", custom)] {
            let plan = DSSurgeHapticPlan(curve: curve)
            for step in 0...1000 {
                let time = curve.duration * Double(step) / 1000
                let visual = curve.sample(at: time / curve.duration).intensity
                XCTAssertEqual(plan.intensity(at: time), visual, accuracy: 1e-9, "\(name) @ \(time)s")
            }
        }
    }

    func testLongEnvelopesAreSplitIntoContiguousCurves() {
        let dense = DSSurgeCurve(keyframes: (0...40).map { .init(Double($0) / 40, Double($0) / 40) }, duration: 4)
        let plan = DSSurgeHapticPlan(curve: dense)
        XCTAssertGreaterThan(plan.curves.count, 1)
        XCTAssertTrue(plan.curves.allSatisfy { $0.count <= DSSurgeHapticPlan.maxControlPoints })
        for (a, b) in zip(plan.curves, plan.curves.dropFirst()) {
            XCTAssertEqual(a.last, b.first, "consecutive curves share their boundary point")
        }
        XCTAssertEqual(plan.flattened.count, dense.keyframes.count)
    }

    func testPopLandsAtTheSameMomentOnBothSides() {
        let plan = DSSurgeHapticPlan(curve: .rise)
        XCTAssertEqual(plan.popTime, DSSurgeCurve.rise.duration)
        XCTAssertNil(DSSurgeHapticPlan(curve: .fall).popTime)
        let early = DSSurgeCurve(keyframes: [.init(0, 0), .init(1, 1)], duration: 2, popAt: 0.25)
        XCTAssertEqual(DSSurgeHapticPlan(curve: early).popTime, 0.5)
    }

    func testReducedDurationKeepsTheShape() {
        let curve = DSSurgeCurve.charge
        let short = curve.withDuration(curve.duration * 0.6)
        XCTAssertEqual(short.keyframes, curve.keyframes)
        XCTAssertEqual(short.sharpness, curve.sharpness)
        XCTAssertEqual(short.popAt, curve.popAt)
        XCTAssertEqual(short.duration, 1.8, accuracy: 1e-12)
        let plan = DSSurgeHapticPlan(curve: short)
        XCTAssertEqual(plan.intensity(at: 0.9), curve.intensity(at: 0.5), accuracy: 1e-9)
    }

    #if canImport(CoreHaptics)
    func testCoreHapticsCurvesCarryThePlanUnchanged() throws {
        let dense = DSSurgeCurve(keyframes: (0...30).map { .init(Double($0) / 30, Double($0 % 7) / 6) }, duration: 3)
        for curve in [DSSurgeCurve.rise, .fall, .charge, dense] {
            let plan = DSSurgeHapticPlan(curve: curve)
            let curves = DSCoreHaptics.parameterCurves(for: plan)
            XCTAssertEqual(curves.count, plan.curves.count)
            for (native, points) in zip(curves, plan.curves) {
                XCTAssertEqual(native.parameterID, .hapticIntensityControl)
                XCTAssertEqual(native.relativeTime, points[0].time, accuracy: 1e-9)
                XCTAssertEqual(native.controlPoints.count, points.count)
                for (control, point) in zip(native.controlPoints, points) {
                    XCTAssertEqual(native.relativeTime + control.relativeTime, point.time, accuracy: 1e-6)
                    XCTAssertEqual(Double(control.value), point.value, accuracy: 1e-6)
                }
            }
            XCTAssertNoThrow(try DSCoreHaptics.pattern(for: plan))
        }
        XCTAssertNoThrow(try DSCoreHaptics.popPattern())
    }
    #endif

    // MARK: Visual mapping

    func testVisualSampleRisesWithIntensityAndRestsEmpty() {
        let rest = DSSurgeSample(intensity: 0)
        XCTAssertEqual(rest.emissionRate, 0)
        XCTAssertEqual(rest.glow, 0)
        var previous = rest
        for step in 1...20 {
            let sample = DSSurgeSample(intensity: Double(step) / 20)
            XCTAssertGreaterThan(sample.emissionRate, previous.emissionRate)
            XCTAssertGreaterThan(sample.speed, previous.speed)
            XCTAssertGreaterThan(sample.moteScale, previous.moteScale)
            XCTAssertGreaterThan(sample.glow, previous.glow)
            previous = sample
        }
    }

    // MARK: Helpers

    private func isMonotonic(_ curve: DSSurgeCurve, increasing: Bool) -> Bool {
        zip(curve.keyframes, curve.keyframes.dropFirst()).allSatisfy {
            increasing ? $1.intensity >= $0.intensity : $1.intensity <= $0.intensity
        }
    }
}

// MARK: - Hold

final class DSSurgeHoldModelTests: XCTestCase {

    func testPressFillsLinearlyAndCompletesOnce() {
        var model = DSSurgeHoldModel(holdDuration: 2)
        model.press(at: 10)
        XCTAssertEqual(model.progress(at: 11), 0.5, accuracy: 1e-12)
        XCTAssertFalse(model.update(at: 11.9))
        XCTAssertTrue(model.update(at: 12))
        XCTAssertFalse(model.update(at: 12.1))
        XCTAssertEqual(model.state, .completed)
        XCTAssertEqual(model.progress(at: 20), 1)
    }

    func testEarlyReleaseSinksMonotonicallyToRest() {
        var model = DSSurgeHoldModel(holdDuration: 2)
        model.press(at: 0)
        model.release(at: 1.2)
        var previous = model.progress(at: 1.2)
        XCTAssertEqual(previous, 0.6, accuracy: 1e-12)
        var time = 1.2
        while model.state != .idle {
            time += 1.0 / 120
            model.update(at: time)
            let current = model.progress(at: time)
            XCTAssertLessThanOrEqual(current, previous + 1e-12)
            previous = current
            XCTAssertLessThan(time, 5, "release must settle")
        }
        XCTAssertEqual(model.progress(at: time), 0)
    }

    func testPressDuringDescentResumesFromCurrentProgress() {
        var model = DSSurgeHoldModel(holdDuration: 2)
        model.press(at: 0)
        model.release(at: 1)
        let resumed = model.progress(at: 1.1)
        XCTAssertLessThan(resumed, 0.5)
        XCTAssertGreaterThan(resumed, 0)
        model.press(at: 1.1)
        XCTAssertEqual(model.progress(at: 1.1), resumed, accuracy: 1e-12)
        XCTAssertEqual(model.progress(at: 1.6), resumed + 0.25, accuracy: 1e-12)
    }

    func testReleaseAtTheEndStillCompletes() {
        var model = DSSurgeHoldModel(holdDuration: 1)
        model.press(at: 0)
        model.release(at: 1.05)
        XCTAssertTrue(model.update(at: 1.05))
        XCTAssertEqual(model.state, .completed)
    }

    func testCancelReturnsToRestButKeepsACompletion() {
        var model = DSSurgeHoldModel(holdDuration: 1)
        model.press(at: 0)
        model.cancel()
        XCTAssertEqual(model.state, .idle)
        model.press(at: 0)
        model.update(at: 1)
        model.cancel()
        XCTAssertEqual(model.state, .completed)
    }
}

// MARK: - Driver

@MainActor
final class DSSurgeDriverTests: XCTestCase {

    func testAutomaticSurgeSamplesTheCurveFromItsStart() {
        let driver = DSSurgeDriver()
        driver.play(.rise, at: 100)
        XCTAssertTrue(driver.needsTicks)
        _ = driver.tick(at: 100 + DSSurgeCurve.rise.duration / 2)
        XCTAssertEqual(driver.progress, 0.5, accuracy: 1e-9)
        XCTAssertEqual(driver.intensity, DSSurgeCurve.rise.intensity(at: 0.5), accuracy: 1e-12)
        XCTAssertEqual(driver.visualIntensity, driver.intensity)
    }

    func testAutomaticSurgePopsAndCompletesThenFades() {
        let driver = DSSurgeDriver()
        driver.play(.rise, at: 0)
        let events = driver.tick(at: DSSurgeCurve.rise.duration)
        XCTAssertEqual(events, [.popped, .completed])
        XCTAssertEqual(driver.burst, 1)
        XCTAssertFalse(driver.isEmitting)
        XCTAssertTrue(driver.needsTicks, "afterglow still ticking")
        _ = driver.tick(at: DSSurgeCurve.rise.duration + DSSurgeDriver.afterglowDuration)
        XCTAssertEqual(driver.visualIntensity, 0)
        XCTAssertFalse(driver.needsTicks)
    }

    func testFallCompletesWithoutAPop() {
        let driver = DSSurgeDriver()
        driver.play(.fall, at: 0)
        XCTAssertEqual(driver.tick(at: 5), [.completed])
        XCTAssertEqual(driver.burst, 0)
    }

    func testHoldDrivesTheSameCurveAndConfirmsOnce() {
        let driver = DSSurgeDriver()
        driver.configureHold(.charge, holdDuration: 2)
        XCTAssertFalse(driver.needsTicks)
        driver.press(at: 0)
        XCTAssertTrue(driver.needsTicks)
        XCTAssertEqual(driver.tick(at: 1), [])
        XCTAssertEqual(driver.intensity, DSSurgeCurve.charge.intensity(at: 0.5), accuracy: 1e-12)
        XCTAssertTrue(driver.isEmitting)
        XCTAssertEqual(driver.tick(at: 2), [.popped, .completed])
        XCTAssertTrue(driver.isCompleted)
        XCTAssertFalse(driver.isEmitting)
        XCTAssertEqual(driver.tick(at: 2.1), [])
        _ = driver.tick(at: 2 + DSSurgeDriver.afterglowDuration)
        XCTAssertFalse(driver.needsTicks)
        XCTAssertEqual(driver.progress, 1, "a confirmed control stays full")
    }

    func testResetHoldReturnsACompletedHoldToRest() {
        let driver = DSSurgeDriver()
        driver.configureHold(.charge, holdDuration: 1)
        driver.press(at: 0)
        _ = driver.tick(at: 1)
        XCTAssertTrue(driver.isCompleted)
        driver.resetHold()
        XCTAssertFalse(driver.isCompleted)
        XCTAssertEqual(driver.progress, 0)
        XCTAssertFalse(driver.needsTicks)
        driver.press(at: 5)
        XCTAssertEqual(driver.tick(at: 6), [.popped, .completed], "a reset hold can complete again")
    }

    func testHoldReleasedEarlySettlesWithoutConfirming() {
        let driver = DSSurgeDriver()
        driver.configureHold(.charge, holdDuration: 2)
        driver.press(at: 0)
        _ = driver.tick(at: 1)
        driver.release(at: 1)
        var time = 1.0
        var events: [DSSurgeDriver.Event] = []
        while driver.needsTicks && time < 5 {
            time += 1.0 / 60
            events += driver.tick(at: time)
        }
        XCTAssertEqual(events, [])
        XCTAssertFalse(driver.isCompleted)
        XCTAssertEqual(driver.intensity, 0, accuracy: 1e-2)
    }
}
