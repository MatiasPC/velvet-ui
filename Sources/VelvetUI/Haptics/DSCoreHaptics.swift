import Foundation
#if canImport(CoreHaptics)
import CoreHaptics
#endif

// MARK: - Design System Core Haptics
// `DSHapticEngine` covers taps with `UIFeedbackGenerator`. A surge needs what a
// feedback generator cannot do: a *continuous* vibration whose intensity moves
// along a curve, steerable in real time. That is Core Haptics, and Core Haptics
// comes with an engine whose lifecycle has to be owned somewhere. This is that
// somewhere — one engine for the whole package:
//
// - **Lazy.** Nothing is created until the first surge asks for it, so apps
//   that never surge never pay for an engine.
// - **Created once.** The engine is kept across uses; only its *running* state
//   comes and goes. Auto-shutdown lets the system power the actuator down when
//   idle, and a new player starts it again.
// - **Self-healing.** `stoppedHandler` marks the engine stopped (backgrounding,
//   audio interruptions, idle shutdown); the next use restarts it.
//   `resetHandler` means the haptic server itself restarted: every existing
//   player is now dead, so the engine is restarted and `generation` advances —
//   long-lived players compare generations and rebuild themselves.
// - **Silent where unsupported.** Simulators, most Macs and some iPads report
//   no haptics; every call there returns `nil` and does nothing.
//
// Internal: `dsSurge` and `DSHoldToConfirm` are its only consumers today.

@MainActor
final class DSCoreHaptics {
    static let shared = DSCoreHaptics()

    /// Advances whenever the haptic server resets. A player created under an
    /// older generation is invalid and must be rebuilt.
    private(set) var generation = 0

    #if canImport(CoreHaptics)
    let supportsHaptics: Bool = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    private var engine: CHHapticEngine?
    private var isRunning = false
    #else
    let supportsHaptics = false
    #endif

    private init() {}

    /// Creates and starts the engine ahead of the first surge, so the first
    /// beat lands without start-up latency. Cheap to call repeatedly.
    func prepare() {
        #if canImport(CoreHaptics)
        _ = runningEngine()
        #endif
    }

    #if canImport(CoreHaptics)

    // MARK: Engine

    /// The engine, created on first use and (re)started if it is not running.
    /// `nil` where haptics are unsupported or the engine refuses to start.
    private func runningEngine() -> CHHapticEngine? {
        guard supportsHaptics else { return nil }
        if engine == nil { engine = makeEngine() }
        guard let engine else { return nil }
        if !isRunning {
            do {
                try engine.start()
                isRunning = true
            } catch {
                return nil
            }
        }
        return engine
    }

    private func makeEngine() -> CHHapticEngine? {
        guard let engine = try? CHHapticEngine() else { return nil }
        engine.playsHapticsOnly = true
        engine.isAutoShutdownEnabled = true
        // Both handlers arrive on an engine-owned queue; hop to the main actor
        // before touching state.
        engine.stoppedHandler = { [weak self] _ in
            Task { @MainActor in self?.isRunning = false }
        }
        engine.resetHandler = { [weak self] in
            Task { @MainActor in self?.handleReset() }
        }
        return engine
    }

    private func handleReset() {
        isRunning = false
        generation += 1
        _ = runningEngine()
    }

    /// Runs `body` against a running engine, retrying once after a restart —
    /// a player call can fail when the engine stopped between our bookkeeping
    /// and the call (the stopped handler is asynchronous).
    private func withEngine<T>(_ body: (CHHapticEngine) throws -> T) -> T? {
        guard let engine = runningEngine() else { return nil }
        if let result = try? body(engine) { return result }
        isRunning = false
        guard let restarted = runningEngine() else { return nil }
        return try? body(restarted)
    }

    // MARK: Automatic surge

    /// Plays a whole surge: the continuous event shaped by its intensity curve
    /// now, and the pop at its scheduled time. Returns the players so the
    /// caller can stop them early.
    @discardableResult
    func play(_ plan: DSSurgeHapticPlan) -> [CHHapticPatternPlayer] {
        withEngine { engine -> [CHHapticPatternPlayer] in
            let hum = try engine.makePlayer(with: Self.pattern(for: plan))
            try hum.start(atTime: CHHapticTimeImmediate)
            var players = [hum]
            // The pop is its own pattern so the intensity curve — a multiplier
            // on every event of its pattern — cannot soften it.
            if let popTime = plan.popTime {
                let pop = try engine.makePlayer(with: Self.popPattern())
                try pop.start(atTime: engine.currentTime + popTime)
                players.append(pop)
            }
            return players
        } ?? []
    }

    // MARK: Interactive surge

    /// Starts an open-ended continuous hum whose intensity the caller steers
    /// with `send(_:to:)`. Lasts at most `maximumDuration` (Core Haptics caps a
    /// continuous event at 30s).
    func startHum(sharpness: Double, initialIntensity: Double, maximumDuration: TimeInterval) -> CHHapticAdvancedPatternPlayer? {
        withEngine { engine in
            let event = Self.continuousEvent(
                sharpness: sharpness,
                duration: min(maximumDuration, Self.maximumContinuousDuration)
            )
            let player = try engine.makeAdvancedPlayer(with: CHHapticPattern(events: [event], parameters: []))
            try player.sendParameters([Self.intensityControl(initialIntensity)], atTime: CHHapticTimeImmediate)
            try player.start(atTime: CHHapticTimeImmediate)
            return player
        }
    }

    /// Steers a hum. Failures are ignored: a dead player means the server reset,
    /// and the caller rebuilds on the next generation check.
    func send(_ intensity: Double, to player: CHHapticAdvancedPatternPlayer) {
        try? player.sendParameters([Self.intensityControl(intensity)], atTime: CHHapticTimeImmediate)
    }

    func stop(_ player: CHHapticPatternPlayer) {
        try? player.stop(atTime: CHHapticTimeImmediate)
    }

    /// The single strong transient that ends a completed surge.
    func pop() {
        _ = withEngine { engine in
            try engine.makePlayer(with: Self.popPattern()).start(atTime: CHHapticTimeImmediate)
        }
    }

    // MARK: Patterns (pure — callable from any isolation, and from tests)

    nonisolated static let maximumContinuousDuration: TimeInterval = 30

    /// One continuous event plus the plan's intensity curves, chunk by chunk,
    /// with no point added, removed or moved.
    nonisolated static func pattern(for plan: DSSurgeHapticPlan) throws -> CHHapticPattern {
        try CHHapticPattern(
            events: [continuousEvent(sharpness: plan.sharpness, duration: plan.duration)],
            parameterCurves: parameterCurves(for: plan)
        )
    }

    nonisolated static func parameterCurves(for plan: DSSurgeHapticPlan) -> [CHHapticParameterCurve] {
        plan.curves.compactMap { points in
            guard let start = points.first?.time else { return nil }
            return CHHapticParameterCurve(
                parameterID: .hapticIntensityControl,
                controlPoints: points.map {
                    .init(relativeTime: $0.time - start, value: Float($0.value))
                },
                relativeTime: start
            )
        }
    }

    nonisolated static func continuousEvent(sharpness: Double, duration: TimeInterval) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(DSSurgeHapticPlan.eventIntensity)),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(sharpness))
            ],
            relativeTime: 0,
            duration: duration
        )
    }

    nonisolated static func popPattern() throws -> CHHapticPattern {
        try CHHapticPattern(events: [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(DSSurgeHapticPlan.popIntensity)),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(DSSurgeHapticPlan.popSharpness))
                ],
                relativeTime: 0
            )
        ], parameters: [])
    }

    private nonisolated static func intensityControl(_ value: Double) -> CHHapticDynamicParameter {
        CHHapticDynamicParameter(parameterID: .hapticIntensityControl, value: Float(min(max(value, 0), 1)), relativeTime: 0)
    }

    #endif
}
