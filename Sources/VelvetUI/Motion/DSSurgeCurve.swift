import Foundation

// MARK: - Design System Surge Curve
// The single source of truth behind `dsSurge` and `DSHoldToConfirm`.
//
// A surge is one number — *intensity*, `0...1` — moving over *progress*,
// `0...1`. Everything else is derived from that number at the same instant:
//
//   progress ──► DSSurgeCurve.intensity(at:) ──┬──► haptic intensity control
//                                              └──► mote rate · speed · size · glow
//
// The haptic side never gets its own copy of the shape. `DSSurgeHapticPlan`
// turns these keyframes into Core Haptics control points one for one, and the
// visual side samples the very same keyframes with the very same (linear)
// interpolation — so the two agree by construction, and a unit test checks it.
//
// Keyframes are interpolated linearly on purpose: that is the only shape both
// a `CHHapticParameterCurve` and a `Canvas` can be guaranteed to share. Smooth
// presets get their smoothness from *density* (13–17 keyframes baked from an
// easing function), not from a second interpolation scheme.

/// The intensity envelope of a surge: keyframes of progress → intensity, a
/// duration for automatic playback, the haptic texture, and an optional pop.
///
///     view.dsSurge(.rise, trigger: step)
///
/// Build your own from keyframes when a preset is not the right shape:
///
///     let swell = DSSurgeCurve(
///         keyframes: [.init(0, 0), .init(0.7, 1), .init(1, 0.4)],
///         duration: 1.8
///     )
public struct DSSurgeCurve: Sendable, Equatable {

    /// One point of the envelope.
    public struct Keyframe: Sendable, Equatable {
        /// Normalized position in the surge, `0...1`.
        public var progress: Double
        /// Strength at that position, `0...1`.
        public var intensity: Double

        public init(_ progress: Double, _ intensity: Double) {
            self.progress = progress
            self.intensity = intensity
        }
    }

    /// Sorted by progress, clamped to `0...1`, always spanning 0 and 1.
    public let keyframes: [Keyframe]
    /// Length of one automatic playback, in seconds. A hold-to-confirm ignores
    /// it: there the finger sets the pace, and only the shape is used.
    public let duration: TimeInterval
    /// Haptic sharpness, clamped to `0.05...0.2`. Low sharpness is what makes
    /// the vibration read as *deep* — a rumble rather than a buzz.
    public let sharpness: Double
    /// Progress at which a single strong transient — the pop — lands, or `nil`
    /// for none. The visual burst fires at the same progress.
    public let popAt: Double?

    /// - Parameters:
    ///   - keyframes: Progress → intensity points. Out-of-range values are
    ///     clamped, order is fixed for you, and the ends are extended flat to
    ///     0 and 1 when missing. An empty list is a flat zero.
    ///   - duration: Seconds for one automatic playback. Minimum 0.1s.
    ///   - sharpness: Haptic sharpness, clamped to `0.05...0.2`.
    ///   - popAt: Progress of the final transient, or `nil` for none.
    public init(
        keyframes: [Keyframe],
        duration: TimeInterval,
        sharpness: Double = 0.1,
        popAt: Double? = nil
    ) {
        self.keyframes = Self.normalized(keyframes)
        self.duration = max(duration, Self.minimumDuration)
        self.sharpness = min(max(sharpness, Self.sharpnessRange.lowerBound), Self.sharpnessRange.upperBound)
        self.popAt = popAt.map { min(max($0, 0), 1) }
    }

    // MARK: Sampling

    /// Intensity at `progress`, linearly interpolated between keyframes.
    /// Progress outside `0...1` is clamped.
    public func intensity(at progress: Double) -> Double {
        let p = min(max(progress, 0), 1)
        guard let upper = keyframes.firstIndex(where: { $0.progress >= p }) else {
            return keyframes.last?.intensity ?? 0
        }
        guard upper > 0 else { return keyframes[upper].intensity }
        let a = keyframes[upper - 1]
        let b = keyframes[upper]
        let span = b.progress - a.progress
        guard span > 0 else { return b.intensity }
        let t = (p - a.progress) / span
        return a.intensity + (b.intensity - a.intensity) * t
    }

    /// Whether the envelope is building (or holding) at `progress`, as opposed
    /// to falling away. Motes gather inward while it builds and drift outward
    /// while it falls, so the direction of travel is read from the same curve.
    func isBuilding(at progress: Double) -> Bool {
        let step = 0.02
        let ahead = intensity(at: min(progress + step, 1))
        let behind = intensity(at: max(progress - step, 0))
        return ahead - behind >= -Self.buildingTolerance
    }

    /// Everything visual at `progress`.
    func sample(at progress: Double) -> DSSurgeSample {
        DSSurgeSample(intensity: intensity(at: progress))
    }

    /// The same shape over a new duration. Used for Reduce Motion, where the
    /// haptic stays but gets shorter; the normalized keyframes, sharpness and
    /// pop position are untouched, so the shortened surge still agrees with
    /// its visuals.
    public func withDuration(_ duration: TimeInterval) -> DSSurgeCurve {
        DSSurgeCurve(keyframes: keyframes, duration: duration, sharpness: sharpness, popAt: popAt)
    }

    // MARK: Limits

    static let sharpnessRange: ClosedRange<Double> = 0.05...0.2
    static let minimumDuration: TimeInterval = 0.1
    /// A plateau with a hair of noise still counts as building.
    static let buildingTolerance: Double = 0.005

    private static func normalized(_ input: [Keyframe]) -> [Keyframe] {
        var points = input
            .map { Keyframe(min(max($0.progress, 0), 1), min(max($0.intensity, 0), 1)) }
            .sorted { $0.progress < $1.progress }
        guard let first = points.first, let last = points.last else {
            return [Keyframe(0, 0), Keyframe(1, 0)]
        }
        if first.progress > 0 { points.insert(Keyframe(0, first.intensity), at: 0) }
        if last.progress < 1 { points.append(Keyframe(1, last.intensity)) }
        return points
    }
}

// MARK: - Presets

public extension DSSurgeCurve {

    /// Builds from nothing to full strength, accelerating, then pops.
    /// The onboarding "something is starting" moment. 2.4s.
    static let rise = DSSurgeCurve.baked(
        duration: 2.4, sharpness: 0.12, popAt: 1
    ) { p in pow(p, 1.8) }

    /// Starts at full strength and sinks away — an exhale after a release.
    /// No pop: a fall ends in silence. 1.6s.
    static let fall = DSSurgeCurve.baked(
        duration: 1.6, sharpness: 0.08, popAt: nil
    ) { p in pow(1 - p, 1.5) }

    /// Charges quickly to a held hum, swells the last stretch, then pops.
    /// The shape of hold-to-confirm. 3.0s.
    static let charge = DSSurgeCurve.baked(
        duration: 3.0, sharpness: 0.15, popAt: 1
    ) { p in
        let knee = 0.55
        let hum = 0.8
        if p < knee {
            let t = p / knee
            return hum * (1 - pow(1 - t, 2.4))            // ease-out into the hum
        }
        let t = (p - knee) / (1 - knee)
        return hum + (1 - hum) * pow(t, 2.2)              // ease-in out of it
    }

}

extension DSSurgeCurve {
    /// Every preset, for the catalog and tests.
    static let presets: [(name: String, curve: DSSurgeCurve)] = [
        ("rise", .rise), ("fall", .fall), ("charge", .charge)
    ]

    /// Keyframes sampled densely from an easing function. 16 samples keeps one
    /// preset inside a single Core Haptics parameter curve while staying smooth
    /// enough that linear interpolation between samples is imperceptible.
    static let bakedSamples = 16

    static func baked(
        duration: TimeInterval,
        sharpness: Double,
        popAt: Double?,
        _ shape: (Double) -> Double
    ) -> DSSurgeCurve {
        let frames = (0..<bakedSamples).map { index -> Keyframe in
            let p = Double(index) / Double(bakedSamples - 1)
            return Keyframe(p, shape(p))
        }
        return DSSurgeCurve(keyframes: frames, duration: duration, sharpness: sharpness, popAt: popAt)
    }
}

// MARK: - Visual Sample

/// What one intensity means on screen. The mapping is the only place the
/// visual side reads intensity, and it never reads time — so whatever drives
/// progress (a clock or a finger), mote density, speed, size and glow follow
/// the haptic exactly.
struct DSSurgeSample: Equatable {
    let intensity: Double

    /// New motes per second. Zero at rest: an idle surge is empty, not dim.
    var emissionRate: Double { Self.peakRate * pow(intensity, 1.2) }
    /// Mote speed at birth, in points per second.
    var speed: Double { Self.speedRange.lowerBound + (Self.speedRange.upperBound - Self.speedRange.lowerBound) * intensity }
    /// Mote size multiplier.
    var moteScale: Double { Self.scaleRange.lowerBound + (Self.scaleRange.upperBound - Self.scaleRange.lowerBound) * intensity }
    /// Halo strength, `0...1`.
    var glow: Double { intensity }

    // Animation shaping, tuned by eye. Not layout — no token applies.
    static let peakRate: Double = 120
    static let speedRange: ClosedRange<Double> = 28...130
    static let scaleRange: ClosedRange<Double> = 0.8...1.7
}
