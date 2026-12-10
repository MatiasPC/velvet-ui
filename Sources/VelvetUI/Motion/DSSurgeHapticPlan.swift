import Foundation

// MARK: - Surge Haptic Plan
// The haptic side of a `DSSurgeCurve`, as plain values: one deep continuous
// event, the intensity-control points that shape it, and where the pop lands.
//
// It is kept free of Core Haptics types so it can be tested on any platform
// and compared point by point with the visual curve. `DSCoreHaptics` turns it
// into a `CHHapticPattern` without adding or moving a single point.

struct DSSurgeHapticPlan: Equatable {

    /// One `hapticIntensityControl` control point, in seconds from pattern start.
    struct Point: Equatable {
        var time: TimeInterval
        var value: Double
    }

    /// Length of the continuous event.
    let duration: TimeInterval
    /// Sharpness of the continuous event.
    let sharpness: Double
    /// Intensity-control curves in playback order. Each holds at most
    /// `maxControlPoints`; consecutive curves share their boundary point, so
    /// the chain is one continuous polyline with no gap and no jump.
    let curves: [[Point]]
    /// Seconds from start at which the pop lands, or `nil`.
    let popTime: TimeInterval?

    /// Core Haptics documents a per-curve control-point ceiling without
    /// publishing one number for every OS; 16 is the conservative value used
    /// across Apple's samples. Longer envelopes are split, never resampled.
    static let maxControlPoints = 16

    /// Event intensity under the control curve. The control is a multiplier, so
    /// a full-strength event lets the curve's value *be* the felt intensity.
    static let eventIntensity: Double = 1
    /// The pop: as strong as the hardware goes, a little crisper than the hum so
    /// it reads as a distinct beat instead of a louder rumble.
    static let popIntensity: Double = 1
    static let popSharpness: Double = 0.5

    init(curve: DSSurgeCurve) {
        duration = curve.duration
        sharpness = curve.sharpness
        popTime = curve.popAt.map { $0 * curve.duration }

        let points = curve.keyframes.map { Point(time: $0.progress * curve.duration, value: $0.intensity) }
        curves = Self.chunked(points)
    }

    /// Intensity the plan asks of the hardware at `time`: linear between
    /// control points, held flat past the ends. This is what the visual curve
    /// must match.
    func intensity(at time: TimeInterval) -> Double {
        let all = flattened
        guard let first = all.first else { return 0 }
        guard time > first.time else { return first.value }
        guard let upper = all.firstIndex(where: { $0.time >= time }) else { return all.last?.value ?? 0 }
        let a = all[upper - 1]
        let b = all[upper]
        let span = b.time - a.time
        guard span > 0 else { return b.value }
        return a.value + (b.value - a.value) * (time - a.time) / span
    }

    /// All control points once, without the shared boundaries repeated.
    var flattened: [Point] {
        var out: [Point] = []
        for curve in curves {
            for point in curve where out.last != point { out.append(point) }
        }
        return out
    }

    private static func chunked(_ points: [Point]) -> [[Point]] {
        guard points.count > maxControlPoints else { return [points] }
        var chunks: [[Point]] = []
        var start = 0
        while start < points.count - 1 {
            let end = min(start + maxControlPoints - 1, points.count - 1)
            chunks.append(Array(points[start...end]))
            start = end   // next chunk begins on this one's last point
        }
        return chunks
    }
}
