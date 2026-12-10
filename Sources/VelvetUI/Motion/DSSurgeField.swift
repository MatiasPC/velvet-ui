import SwiftUI
#if canImport(CoreHaptics)
import CoreHaptics
#endif

// MARK: - Design System Surge Field
// The engine room behind `dsSurge` and `DSHoldToConfirm`: a driver that owns
// progress and the haptics, and a layer that draws what that progress means.
//
// Synchronisation rule: there is exactly one clock and one curve.
//
// - **Automatic.** `play` schedules the whole haptic envelope at once (Core
//   Haptics runs it on its own real-time thread) and records the same instant
//   as the visual start. Every frame the layer computes progress from that
//   instant and samples the same `DSSurgeCurve`, so the two never drift and no
//   timer is involved.
// - **Interactive.** The finger moves progress; every frame the driver samples
//   the curve once and sends that single value both to the haptic player
//   (`sendParameters`) and to the visuals.
//
// The timeline only runs while a surge is live or motes are still fading.
// Decorative drawing stops with an inactive scene, while an interactive hold
// keeps ticking — its progress is the interaction, not decoration.

// MARK: - Driver

@MainActor @Observable
final class DSSurgeDriver {

    enum Event: Equatable {
        /// The pop landed: one strong transient and a radial burst.
        case popped
        /// The surge reached the end of its curve (automatic) or the hold filled.
        case completed
    }

    private enum Run: Equatable {
        case idle
        case auto(start: TimeInterval, popped: Bool)
        case hold(DSSurgeHoldModel)
        /// After the end: the visual halo eases out while the pop rings down.
        case afterglow(start: TimeInterval, from: Double)
    }

    // MARK: Observed state

    /// Position along the curve, `0...1`.
    private(set) var progress: Double = 0
    /// `curve.intensity(at: progress)` — the value both outputs received.
    private(set) var intensity: Double = 0
    /// Intensity shown on screen. Equals `intensity` while a surge runs; during
    /// the afterglow it eases to zero after the haptic has already ended.
    private(set) var visualIntensity: Double = 0
    /// Bumped once per pop. The layer fires its burst on change.
    private(set) var burst = 0
    private(set) var curve: DSSurgeCurve = .rise
    private var run: Run = .idle

    // MARK: Haptics (not observed — never drawn)

    @ObservationIgnored private let haptics = DSCoreHaptics.shared
    #if canImport(CoreHaptics)
    @ObservationIgnored private var scheduled: [CHHapticPatternPlayer] = []
    @ObservationIgnored private var hum: CHHapticAdvancedPatternPlayer?
    #endif
    @ObservationIgnored private var humGeneration = 0
    @ObservationIgnored private var lastSent: (value: Double, time: TimeInterval)?

    // MARK: Tuning

    /// The halo eases out over this long after a surge ends.
    static let afterglowDuration: TimeInterval = 0.45
    /// `sendParameters` is cheap but not free; skip updates the hand cannot feel.
    static let sendThreshold: Double = 0.01
    /// …but refresh at least this often so a slow hold never goes stale.
    static let sendInterval: TimeInterval = 0.1

    // MARK: Queries

    /// Whether the layer must keep ticking.
    var needsTicks: Bool { (run != .idle && !isHoldAtRest) || afterglowStart != nil }

    var isPressing: Bool {
        if case let .hold(model) = run { return model.isPressing }
        return false
    }

    var isCompleted: Bool {
        if case let .hold(model) = run { return model.state == .completed }
        return false
    }

    /// Motes are born only while energy is actually flowing.
    var isEmitting: Bool {
        switch run {
        case .auto: return intensity > 0.001
        case let .hold(model): return model.isActive && intensity > 0.001
        case .idle, .afterglow: return false
        }
    }

    /// Direction of travel for new motes: inward while building, out while falling.
    var isBuilding: Bool { curve.isBuilding(at: progress) }

    private var isHoldAtRest: Bool {
        if case let .hold(model) = run { return !model.isActive }
        return false
    }

    // MARK: Automatic

    /// Plays `curve` from the start, interrupting whatever was running.
    func play(_ curve: DSSurgeCurve, at now: TimeInterval) {
        stopHaptics()
        self.curve = curve
        run = .auto(start: now, popped: false)
        apply(progress: 0)
        #if canImport(CoreHaptics)
        scheduled = haptics.play(DSSurgeHapticPlan(curve: curve))
        #endif
    }

    // MARK: Interactive

    /// Arms the driver for hold-to-confirm. Call again to change the curve or
    /// duration; a completed hold stays completed.
    func configureHold(_ curve: DSSurgeCurve, holdDuration: TimeInterval) {
        self.curve = curve
        if case let .hold(model) = run, model.holdDuration == holdDuration { return }
        if isCompleted { return }
        run = .hold(DSSurgeHoldModel(holdDuration: holdDuration))
    }

    /// Back to an empty, uncompleted hold — after a refused action, so the
    /// control can be held again. Call inside `withAnimation` to let anything
    /// drawn from `progress` (a ring) ease back instead of snapping.
    func resetHold() {
        guard case let .hold(model) = run else { return }
        stopHaptics()
        afterglowStart = nil
        run = .hold(DSSurgeHoldModel(holdDuration: model.holdDuration))
        apply(progress: 0)
    }

    func press(at now: TimeInterval) {
        guard case var .hold(model) = run else { return }
        model.press(at: now)
        run = .hold(model)
        apply(progress: model.progress(at: now))
        startHumIfNeeded()
    }

    func release(at now: TimeInterval) {
        guard case var .hold(model) = run else { return }
        model.release(at: now)
        run = .hold(model)
    }

    // MARK: Tick

    /// Advances to `now`. The layer calls this once per frame; it is the only
    /// place progress moves.
    func tick(at now: TimeInterval) -> [Event] {
        switch run {
        case .idle:
            return []

        case let .auto(start, popped):
            let p = min(max((now - start) / curve.duration, 0), 1)
            apply(progress: p)
            var events: [Event] = []
            var hasPopped = popped
            if let popAt = curve.popAt, !hasPopped, p >= popAt {
                hasPopped = true
                burst += 1
                events.append(.popped)
            }
            if p >= 1 {
                events.append(.completed)
                enterAfterglow(at: now)
            } else {
                run = .auto(start: start, popped: hasPopped)
            }
            return events

        case var .hold(model):
            // Completed: the run itself stays `.completed` (the control keeps
            // showing a full fill); only the halo eases out.
            if let start = afterglowStart {
                visualIntensity = Self.afterglow(from: intensity, elapsed: now - start)
                if now - start >= Self.afterglowDuration {
                    visualIntensity = 0
                    afterglowStart = nil
                }
                return []
            }
            let didComplete = model.update(at: now)
            run = .hold(model)
            guard didComplete else {
                apply(progress: model.progress(at: now))
                steerHum(at: now, active: model.isActive)
                return []
            }
            apply(progress: 1)
            stopHaptics()
            afterglowStart = now
            guard curve.popAt != nil else { return [.completed] }
            haptics.pop()
            burst += 1
            return [.popped, .completed]

        case let .afterglow(start, from):
            let elapsed = now - start
            visualIntensity = Self.afterglow(from: from, elapsed: elapsed)
            if elapsed >= Self.afterglowDuration {
                visualIntensity = 0
                run = .idle
            }
            return []
        }
    }

    /// Stops everything at once: haptics silent, visuals at rest. A completed
    /// hold stays completed.
    func cancel() {
        stopHaptics()
        afterglowStart = nil
        switch run {
        case var .hold(model):
            model.cancel()
            run = .hold(model)
            apply(progress: model.state == .completed ? 1 : 0)
            if model.state == .completed { visualIntensity = 0 }
        default:
            run = .idle
            apply(progress: 0)
        }
    }

    // MARK: Private

    /// Set while a completed hold's halo eases out.
    private var afterglowStart: TimeInterval?

    private func apply(progress p: Double) {
        progress = p
        intensity = curve.intensity(at: p)
        visualIntensity = intensity
    }

    private func enterAfterglow(at now: TimeInterval) {
        let from = intensity
        progress = 0
        intensity = 0
        run = .afterglow(start: now, from: from)
    }

    /// Ease-out from `from` to zero over `afterglowDuration`.
    static func afterglow(from: Double, elapsed: TimeInterval) -> Double {
        let t = min(max(elapsed / afterglowDuration, 0), 1)
        return from * pow(1 - t, 2)
    }

    private func startHumIfNeeded() {
        #if canImport(CoreHaptics)
        guard hum == nil || humGeneration != haptics.generation else { return }
        hum = haptics.startHum(
            sharpness: curve.sharpness,
            initialIntensity: intensity,
            maximumDuration: DSCoreHaptics.maximumContinuousDuration
        )
        humGeneration = haptics.generation
        lastSent = nil
        #endif
    }

    private func steerHum(at now: TimeInterval, active: Bool) {
        #if canImport(CoreHaptics)
        guard active else {
            // Settled back to rest: silence the hum rather than idling at zero.
            if let hum { haptics.stop(hum) }
            hum = nil
            lastSent = nil
            return
        }
        // The server reset under us: the old player is dead, build a new one.
        if hum != nil, humGeneration != haptics.generation { hum = nil; startHumIfNeeded() }
        guard let hum else { return }
        if let lastSent,
           abs(lastSent.value - intensity) < Self.sendThreshold,
           now - lastSent.time < Self.sendInterval { return }
        haptics.send(intensity, to: hum)
        lastSent = (intensity, now)
        #endif
    }

    private func stopHaptics() {
        #if canImport(CoreHaptics)
        scheduled.forEach { haptics.stop($0) }
        scheduled = []
        if let hum { haptics.stop(hum) }
        hum = nil
        #endif
        lastSent = nil
    }
}

// MARK: - Metrics

private enum Metrics {
    /// How far beyond its host the layer draws: room for the halo and the burst.
    static let margin: CGFloat = DSSpacing.massive

    // Animation shaping, tuned by eye — no token applies. Distances are
    // multiples of the host's corner radius (half its short side), so an icon
    // and a full-width pill get the same proportions.

    static let capacity = 180
    static let lifetimeRange: ClosedRange<TimeInterval> = 0.6...1.1
    static let sizeRange: ClosedRange<CGFloat> = 1.2...2.8
    /// Gathering motes are born this far outside the edge (× corner radius)…
    static let gatherBirth: ClosedRange<CGFloat> = 0.25...0.9
    /// …and sink this far under it before vanishing, as if absorbed.
    static let gatherDepth: CGFloat = 0.4
    /// Released motes are born on the edge.
    static let releaseBirth: ClosedRange<CGFloat> = -0.08...0.08
    static let drag: Double = 2.2
    static let wobbleAmplitude: CGFloat = 1.5
    static let wobbleFrequency: Double = 4
    static let speedJitter: ClosedRange<Double> = 0.7...1.3
    static let peakOpacity: Double = 0.75
    static let attack: Double = 0.2
    static let blur: CGFloat = 1.2

    static let burstCount = 32
    static let burstSpeed: ClosedRange<CGFloat> = 70...160
    static let burstScale: CGFloat = 1.4

    /// Halo: the host's capsule grown by `haloOutset` (× corner radius, plus
    /// `haloGrowth` at full intensity — never under Reduce Motion), softened
    /// by `haloBlur`. Both are capped so the glow never meets the layer edge.
    static let haloOutset: CGFloat = 0.25
    static let haloGrowth: CGFloat = 0.35
    static let haloBlur: CGFloat = 0.5
    static let haloOpacityLight: Double = 0.35
    static let haloOpacityDark: Double = 0.55
}

// MARK: - Capsule geometry

/// The host's outline as a capsule — a circle for a square host, a pill for a
/// wide or tall one — parameterised by arc length, so motes spread evenly along
/// a long pill instead of crowding its ends.
struct DSSurgeCapsule: Equatable {
    let rect: CGRect

    var radius: CGFloat { min(rect.width, rect.height) / 2 }
    private var isVertical: Bool { rect.height > rect.width }
    private var straight: CGFloat { abs(rect.width - rect.height) }
    var perimeter: CGFloat { 2 * straight + 2 * .pi * radius }

    /// Point on the outline at `fraction` (`0..<1`) of its length, and the unit
    /// outward normal there.
    func point(at fraction: CGFloat) -> (point: CGPoint, normal: CGVector) {
        let r = radius, l = straight
        var d = (fraction - fraction.rounded(.down)) * perimeter
        // Work in a frame whose long axis is x, then swap back for tall hosts.
        let half = l / 2
        var p: CGPoint
        var n: CGVector
        if d < l {
            p = CGPoint(x: -half + d, y: -r); n = CGVector(dx: 0, dy: -1)
        } else if d < l + .pi * r {
            d -= l
            let a = -CGFloat.pi / 2 + d / max(r, 0.001)
            p = CGPoint(x: half + cos(a) * r, y: sin(a) * r); n = CGVector(dx: cos(a), dy: sin(a))
        } else if d < 2 * l + .pi * r {
            d -= l + .pi * r
            p = CGPoint(x: half - d, y: r); n = CGVector(dx: 0, dy: 1)
        } else {
            d -= 2 * l + .pi * r
            let a = CGFloat.pi / 2 + d / max(r, 0.001)
            p = CGPoint(x: -half + cos(a) * r, y: sin(a) * r); n = CGVector(dx: cos(a), dy: sin(a))
        }
        if isVertical {
            p = CGPoint(x: p.y, y: p.x)
            n = CGVector(dx: n.dy, dy: n.dx)
        }
        return (CGPoint(x: rect.midX + p.x, y: rect.midY + p.y), n)
    }

    func path(outset: CGFloat) -> Path {
        let grown = rect.insetBy(dx: -outset, dy: -outset)
        return Path(roundedRect: grown, cornerRadius: min(grown.width, grown.height) / 2, style: .continuous)
    }
}

// MARK: - Mote

/// One mote, analytic from its birth state: the draw closure computes position
/// and opacity and never mutates.
private struct DSSurgeMote {
    var birth: TimeInterval = 0
    var lifetime: TimeInterval = 0
    /// Where along the outline it was born, `0..<1`.
    var fraction: CGFloat = 0
    /// Birth distance outside the edge, × corner radius. Negative is inside.
    var offset: CGFloat = 0
    /// Speed along the outward normal, pt/s. Negative travels inward.
    var speed: CGFloat = 0
    var size: CGFloat = 0
    var colorIndex = 0
    var wobblePhase: Double = 0

    func isAlive(at now: TimeInterval) -> Bool { lifetime > 0 && now - birth < lifetime }

    /// Distance outside the edge at `now`, in points.
    func distance(at now: TimeInterval, radius: CGFloat) -> CGFloat {
        let age = now - birth
        let travel = CGFloat((1 - exp(-Metrics.drag * age)) / Metrics.drag)
        let d = offset * radius + speed * travel
        return speed < 0 ? max(d, -radius * Metrics.gatherDepth) : d
    }

    func position(at now: TimeInterval, on capsule: DSSurgeCapsule) -> CGPoint {
        let (edge, n) = capsule.point(at: fraction)
        let d = distance(at: now, radius: capsule.radius)
        let sway = Metrics.wobbleAmplitude * CGFloat(sin((now - birth) * Metrics.wobbleFrequency + wobblePhase))
        // Along the normal, plus a small sway along the edge.
        return CGPoint(x: edge.x + n.dx * d - n.dy * sway, y: edge.y + n.dy * d + n.dx * sway)
    }

    func envelope(at now: TimeInterval, radius: CGFloat) -> Double {
        let unit = min(max((now - birth) / lifetime, 0), 1)
        var value = min(unit / Metrics.attack, 1) * max(1 - pow(unit, 1.6), 0)
        if speed < 0 {
            // Gathering motes dim as they sink under the edge.
            let floor = -radius * Metrics.gatherDepth
            let fade = (distance(at: now, radius: radius) - floor) / max(radius * 0.35, 1)
            value *= Double(min(max(fade, 0), 1))
        }
        return value
    }
}

// MARK: - Layer

/// Draws a driver's surge — halo and motes — around the outline of its host,
/// and is the per-frame clock that advances the driver. Apply as a background
/// widened by `margin`:
///
///     content.background {
///         DSSurgeLayer(driver: driver).padding(-DSSurgeLayer.margin)
///     }
struct DSSurgeLayer: View {
    let driver: DSSurgeDriver
    /// One color for halo and motes. `nil` uses the theme's accent and ink.
    var tint: Color?
    var onEvent: (DSSurgeDriver.Event) -> Void = { _ in }

    /// How far beyond its host the layer draws. Apply as negative padding.
    static let margin: CGFloat = Metrics.margin

    @State private var motes = [DSSurgeMote](repeating: DSSurgeMote(), count: Metrics.capacity)
    @State private var cursor = 0
    @State private var pending: Double = 0
    @State private var lastTick: TimeInterval?
    @State private var drainsUntil: TimeInterval = 0
    @State private var isDraining = false

    @DSThemed private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.scenePhase) private var scenePhase

    /// The halo is a fade, so it survives Reduce Motion; nothing is drawn for a
    /// scene the user cannot see.
    private var drawsDecoration: Bool { scenePhase == .active }
    /// Motes are pure decoration: Reduce Motion and Reduce Transparency both
    /// mean "no ambient light effects", so they are not drawn at all.
    private var drawsMotes: Bool { drawsDecoration && !reduceMotion && !reduceTransparency }

    var body: some View {
        let ticking = driver.needsTicks || isDraining
        TimelineView(.animation(paused: !ticking)) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            Group {
                if drawsDecoration {
                    Canvas { context, size in draw(in: &context, size: size, at: now) }
                } else {
                    Color.clear
                }
            }
            .onChange(of: timeline.date) { _, date in
                advance(to: date.timeIntervalSinceReferenceDate)
            }
        }
        .onChange(of: driver.burst) { _, _ in
            guard drawsMotes else { return }
            spawnBurst(at: Date.now.timeIntervalSinceReferenceDate)
        }
        .onChange(of: drawsMotes) { _, allowed in
            if !allowed { clearMotes() }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Draw

    private func capsule(in size: CGSize) -> DSSurgeCapsule {
        DSSurgeCapsule(rect: CGRect(origin: .zero, size: size).insetBy(dx: Metrics.margin, dy: Metrics.margin))
    }

    private var colors: [Color] {
        if let tint { return [tint] }
        return [theme.accent, theme.ink]
    }

    /// Pure: reads state and paints.
    private func draw(in context: inout GraphicsContext, size: CGSize, at now: TimeInterval) {
        let shape = capsule(in: size)
        guard shape.rect.width > 0, shape.rect.height > 0 else { return }
        let r = shape.radius
        let glow = driver.visualIntensity
        let additive = theme.isDark
        if additive { context.blendMode = .plusLighter }

        if glow > 0.001 {
            let growth = reduceMotion ? 0 : Metrics.haloGrowth * CGFloat(glow)
            let outset = min(r * (Metrics.haloOutset + growth), Metrics.margin * 0.45)
            let blur = min(r * Metrics.haloBlur, Metrics.margin * 0.35)
            let peak = glow * (additive ? Metrics.haloOpacityDark : Metrics.haloOpacityLight)
            let haloColor = tint ?? theme.accent
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: blur))
                layer.fill(shape.path(outset: outset), with: .color(haloColor.opacity(peak)))
            }
        }

        guard drawsMotes else { return }
        let palette = colors
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: Metrics.blur))
            for mote in motes where mote.isAlive(at: now) {
                let alpha = mote.envelope(at: now, radius: r) * Metrics.peakOpacity
                guard alpha > 0.01 else { continue }
                let point = mote.position(at: now, on: shape)
                let half = mote.size / 2
                layer.fill(
                    Path(ellipseIn: CGRect(x: point.x - half, y: point.y - half, width: mote.size, height: mote.size)),
                    with: .color(palette[mote.colorIndex % palette.count].opacity(alpha))
                )
            }
        }
    }

    // MARK: Simulation

    /// Once per frame, outside the draw closure: advance the driver, then emit.
    private func advance(to now: TimeInterval) {
        defer { lastTick = now }
        driver.tick(at: now).forEach(onEvent)

        if isDraining, now >= drainsUntil, !driver.isEmitting { isDraining = false }

        guard drawsMotes, let previous = lastTick else {
            pending = 0
            return
        }
        let delta = now - previous
        // A resumed timeline must not dump the buffer in one frame.
        guard delta > 0, delta < 0.5, driver.isEmitting else {
            pending = 0
            return
        }

        let sample = DSSurgeSample(intensity: driver.intensity)
        pending += sample.emissionRate * delta
        let building = driver.isBuilding
        while pending >= 1 {
            pending -= 1
            spawn(at: now, sample: sample, building: building)
        }
    }

    private func spawn(at now: TimeInterval, sample: DSSurgeSample, building: Bool) {
        let speed = CGFloat(sample.speed * Double.random(in: Metrics.speedJitter))
        write(DSSurgeMote(
            birth: now,
            lifetime: .random(in: Metrics.lifetimeRange),
            fraction: .random(in: 0..<1),
            offset: .random(in: building ? Metrics.gatherBirth : Metrics.releaseBirth),
            speed: building ? -speed : speed,
            size: .random(in: Metrics.sizeRange) * CGFloat(sample.moteScale),
            colorIndex: .random(in: 0..<64),
            wobblePhase: .random(in: 0..<(2 * .pi))
        ), now: now)
    }

    private func spawnBurst(at now: TimeInterval) {
        for index in 0..<Metrics.burstCount {
            let fraction = (CGFloat(index) + .random(in: -0.3...0.3)) / CGFloat(Metrics.burstCount)
            write(DSSurgeMote(
                birth: now,
                lifetime: .random(in: Metrics.lifetimeRange),
                fraction: fraction,
                offset: .random(in: Metrics.releaseBirth),
                speed: .random(in: Metrics.burstSpeed),
                size: .random(in: Metrics.sizeRange) * Metrics.burstScale,
                colorIndex: index,
                wobblePhase: .random(in: 0..<(2 * .pi))
            ), now: now)
        }
    }

    private func write(_ mote: DSSurgeMote, now: TimeInterval) {
        motes[cursor] = mote
        cursor = (cursor + 1) % Metrics.capacity
        drainsUntil = max(drainsUntil, now + mote.lifetime)
        isDraining = true
    }

    private func clearMotes() {
        motes = [DSSurgeMote](repeating: DSSurgeMote(), count: Metrics.capacity)
        cursor = 0
        pending = 0
        isDraining = false
    }
}
