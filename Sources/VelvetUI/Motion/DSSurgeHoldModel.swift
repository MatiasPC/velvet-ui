import SwiftUI

// MARK: - Surge Hold Model
// Progress for a hold-to-confirm, as a pure function of injected timestamps.
//
// Pressing fills linearly over `holdDuration` — linear because the finger is
// the clock, and a hold that sped up or slowed down would make the threshold
// impossible to anticipate. Releasing early sinks back on a spring (the
// `DSAnimation.springGentle` constants), sampled analytically so the haptic
// intensity can follow it frame by frame. Pressing again mid-descent picks up
// from wherever progress is, never from zero.

struct DSSurgeHoldModel: Equatable {

    enum State: Equatable {
        case idle
        case pressing(start: TimeInterval, from: Double)
        case releasing(start: TimeInterval, from: Double)
        case completed
    }

    let holdDuration: TimeInterval
    private(set) var state: State = .idle

    /// Same response and damping as `DSAnimation.springGentle`, which is frozen.
    /// `Animation` cannot be sampled, so the values are restated as a `Spring`.
    static let releaseSpring = Spring(response: 0.6, dampingRatio: 0.8)
    /// Progress below this after a release counts as back at rest.
    static let restEpsilon: Double = 0.001

    init(holdDuration: TimeInterval) {
        self.holdDuration = max(holdDuration, 0.1)
    }

    var isPressing: Bool {
        if case .pressing = state { return true }
        return false
    }

    /// Ticks are needed while pressing or settling back.
    var isActive: Bool {
        switch state {
        case .pressing, .releasing: return true
        case .idle, .completed: return false
        }
    }

    func progress(at now: TimeInterval) -> Double {
        switch state {
        case .idle:
            return 0
        case .completed:
            return 1
        case let .pressing(start, from):
            return min(from + max(now - start, 0) / holdDuration, 1)
        case let .releasing(start, from):
            // The spring travels 0 → `from`; progress is what is left of it.
            // Starting at rest, an underdamped spring rises monotonically until
            // it first reaches its target, so progress falls monotonically to
            // zero — `update` ends the release there, before any overshoot.
            let travelled = Self.releaseSpring.value(target: from, time: max(now - start, 0))
            return min(max(from - travelled, 0), 1)
        }
    }

    mutating func press(at now: TimeInterval) {
        switch state {
        case .idle, .releasing:
            state = .pressing(start: now, from: progress(at: now))
        case .pressing, .completed:
            break
        }
    }

    mutating func release(at now: TimeInterval) {
        guard case .pressing = state else { return }
        let current = progress(at: now)
        // A release on or after the full hold still counts: stay pressing so
        // the next `update` reports the completion, exactly once.
        guard current < 1 else { return }
        state = .releasing(start: now, from: current)
    }

    /// Advances state at `now`. Returns `true` exactly once, on the tick the
    /// hold completes.
    @discardableResult
    mutating func update(at now: TimeInterval) -> Bool {
        switch state {
        case .pressing:
            if progress(at: now) >= 1 {
                state = .completed
                return true
            }
        case .releasing:
            if progress(at: now) <= Self.restEpsilon { state = .idle }
        case .idle, .completed:
            break
        }
        return false
    }

    /// Back to rest at once — the scene went inactive or the view went away.
    mutating func cancel() {
        if state != .completed { state = .idle }
    }
}
