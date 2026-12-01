import SwiftUI

// MARK: - Design System Waveform
// The scrubber of a voice message, a podcast episode, a voice memo or a
// recording: a row of bars drawn from the audio's loudness, the played part in
// the accent and the rest in a quiet tone. DSAudioBars is the *live* "sound is
// playing" equaliser with no position; DSSlider is a plain track. Neither shows
// what the clip looks like, which is how people find the spot they want ("the
// loud bit after the pause").
//
// Touch anywhere to jump there; drag to scrub. While the finger is down a slim
// playhead appears and the bars around it swell a little, like a loupe, so the
// spot under the finger is readable. The binding follows the finger, outside
// updates (a playback timer) are ignored until the finger lifts, and `onSeek`
// runs once with the final position: that's where you seek your player.
//
// Haptics: a `.selection` tick when the finger catches the playhead, and a firm
// `.rigid` detent on arriving at either end. Nothing in between, so scrubbing
// never buzzes. VoiceOver sees one adjustable element that reads the time
// ("0:21 of 0:42") when you pass `duration`, a percentage otherwise.
//
// Technique: the samples are bucketed to one peak per bar for the width on
// screen (pure, unit-tested `DSWaveformLogic`), and the bars are painted in a
// `Canvas` twice, the played copy clipped at the playhead, so the fill edge is
// smooth even mid-bar. The row is an `Animatable` view driven by three values
// (fill, entrance growth, loupe swell). The look is the familiar messaging-app
// voice-note waveform; original implementation.

// MARK: - Metrics

private enum Metrics {
    /// Bar width (DSSpacing.xxs, 4) and the gap between bars (xxxs, 2): a bar
    /// every 6 pt.
    static let barWidth: CGFloat = DSSpacing.xxs
    static let barGap: CGFloat = DSSpacing.xxxs
    /// The row's height (DSSpacing.huge, 48), which also clears the 44 pt target.
    static let height: CGFloat = DSSpacing.huge
    /// A silent bar is a dot, never nothing.
    static let minBarHeight: CGFloat = DSSpacing.xxs
    /// How far the loupe reaches either side of the finger.
    static let loupeRadius: CGFloat = DSSpacing.xxxl
    /// The playhead shown while scrubbing.
    static let playheadWidth: CGFloat = DSSpacing.xxxs
    static let disabledOpacity: Double = 0.5
}

// MARK: - Logic

/// The rules behind `DSWaveform`: how samples become bars, where a touch
/// lands, the loupe, the spoken value and the VoiceOver step. Pure and free of
/// view state, so it is unit-tested without rendering.
enum DSWaveformLogic {
    /// How much taller the bar under the finger grows.
    static let maxSwell: Double = 0.3
    /// More bars than this are never drawn, whatever the width.
    static let maxBars = 1_000

    // MARK: Bars

    /// How many bars of `barWidth`, `gap` apart, fit in `width`. 0 until the
    /// row has a usable width.
    static func barCount(width: CGFloat, barWidth: CGFloat, gap: CGFloat) -> Int {
        let pitch = barWidth + gap
        guard width.isFinite, width >= barWidth, pitch > 0 else { return 0 }
        return min(maxBars, Int(((width + gap) / pitch).rounded(.down)))
    }

    /// One level per bar, `0...1`: the loudest sample in each bar's share of
    /// `samples`, relative to the loudest sample overall. Negative samples
    /// count by their size, non-finite ones as silence. Fewer samples than bars
    /// are stretched (a sample covers several bars); no samples, or only
    /// silence, give a flat row of zeros.
    static func levels(from samples: [Double], count: Int) -> [Double] {
        let count = min(max(count, 0), maxBars)
        guard count > 0 else { return [] }
        let clean = samples.map { $0.isFinite ? abs($0) : 0 }
        guard let peak = clean.max(), peak > 0 else { return Array(repeating: 0, count: count) }
        let n = clean.count
        return (0..<count).map { bar in
            let start = bar * n / count
            let end = min(n, max(start + 1, (bar + 1) * n / count))
            return (clean[start..<end].max() ?? 0) / peak
        }
    }

    /// The height of a bar of `level`: from a dot at silence up to `maxHeight`,
    /// scaled by the entrance `grow` (0...1), then lifted by the loupe `swell`
    /// (0...1). `maxHeight` leaves room for the swell.
    static func barHeight(level: Double, maxHeight: CGFloat, minHeight: CGFloat, grow: Double = 1, swell: Double = 0) -> CGFloat {
        let level = level.isFinite ? min(max(level, 0), 1) : 0
        let grow = grow.isFinite ? min(max(grow, 0), 1) : 1
        let swell = swell.isFinite ? min(max(swell, 0), 1) : 0
        let base = minHeight + max(0, maxHeight - minHeight) * CGFloat(level * grow)
        return base * CGFloat(1 + maxSwell * swell)
    }

    /// The loupe's weight on a bar `distance` points from the finger: 1 under
    /// it, easing to 0 at `radius` and beyond.
    static func swell(distance: CGFloat, radius: CGFloat) -> Double {
        guard radius > 0, distance.isFinite else { return 0 }
        let d = Double(abs(distance) / radius)
        guard d < 1 else { return 0 }
        return 0.5 * (1 + cos(Double.pi * d))
    }

    // MARK: Position

    /// `progress` limited to `0...1`. NaN is the start.
    static func clamped(_ progress: Double) -> Double {
        guard !progress.isNaN else { return 0 }
        return min(max(progress, 0), 1)
    }

    /// The position under a touch at `x`. `nil` until the row is measured.
    static func progress(atX x: CGFloat, width: CGFloat) -> Double? {
        guard width.isFinite, width > 0, x.isFinite else { return nil }
        return clamped(Double(x / width))
    }

    static func isAtEnd(_ progress: Double) -> Bool {
        progress <= 1e-9 || progress >= 1 - 1e-9
    }

    // MARK: VoiceOver

    /// "0:21 of 0:42" with a duration, "50 percent" without one.
    static func accessibilityValue(progress: Double, duration: TimeInterval?) -> String {
        let progress = clamped(progress)
        guard let duration, duration.isFinite, duration > 0 else {
            return "\(Int((progress * 100).rounded())) percent"
        }
        return "\(timeString(progress * duration)) of \(timeString(duration))"
    }

    /// A clock reading, rounded to the second: "0:07", "2:05", "1:02:09".
    static func timeString(_ seconds: TimeInterval) -> String {
        let total = seconds.isFinite ? Int(min(max(seconds, 0), 1e9).rounded()) : 0
        let hours = total / 3600, minutes = total / 60 % 60, secs = total % 60
        func twoDigits(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        return hours > 0 ? "\(hours):\(twoDigits(minutes)):\(twoDigits(secs))" : "\(minutes):\(twoDigits(secs))"
    }

    /// One VoiceOver swipe from `progress` in `direction` (+1 on, −1 back): a
    /// tenth of the clip in whole seconds, between 1 and 5 seconds, when the
    /// duration is known; otherwise 5%. Always lands in `0...1`.
    static func adjusted(_ progress: Double, direction: Int, duration: TimeInterval?) -> Double {
        let sign: Double = direction >= 0 ? 1 : -1
        let step: Double
        if let duration, duration.isFinite, duration > 0 {
            step = min(5, max(1, (duration / 10).rounded(.down))) / duration
        } else {
            step = 0.05
        }
        return clamped(clamped(progress) + sign * step)
    }
}

/// The haptic beat of a scrub: a tick when the finger catches the playhead, a
/// firm detent on arriving at either end, nothing in between.
struct DSWaveformFeedback: Equatable {
    private(set) var atEnd = false

    /// Touch-down at `progress`: always the catch tick, and remembers whether
    /// it started at an end, so staying there is silent.
    mutating func begin(at progress: Double) -> DSHapticStyle {
        atEnd = DSWaveformLogic.isAtEnd(progress)
        return .selection
    }

    mutating func haptic(for progress: Double) -> DSHapticStyle? {
        let now = DSWaveformLogic.isAtEnd(progress)
        defer { atEnd = now }
        return now && !atEnd ? .rigid : nil
    }

    mutating func reset() { atEnd = false }
}

// MARK: - DSWaveform

/// A scrubbable audio waveform: a voice message, a podcast, a recording.
///
///     DSWaveform(samples, progress: $progress, duration: 42,
///                accessibilityLabel: "Voice message") { player.seek(to: $0 * 42) }
///
/// `samples` are loudness values (any scale; only their size matters), bucketed
/// to one bar per 6 pt. The played part is drawn in the accent. Touch to jump,
/// drag to scrub: the binding follows the finger, and `onSeek` runs once when
/// it lifts. While the finger is down the waveform ignores outside writes to
/// `progress`, so a playback timer can't fight it. VoiceOver reads the time
/// when you pass `duration`.
public struct DSWaveform: View {

    // MARK: Configuration

    private let samples: [Double]
    @Binding private var progress: Double
    private let duration: TimeInterval?
    private let accent: Color?
    private let accessibilityLabelText: String
    private let onSeek: ((Double) -> Void)?

    // MARK: State

    /// The position under the finger, `nil` between scrubs.
    @State private var scrub: Double?
    /// Where the finger is, for the loupe; kept after a lift so it fades in place.
    @State private var fingerX: CGFloat = 0
    @State private var feedback = DSWaveformFeedback()
    @State private var width: CGFloat = 0
    /// The entrance: bars grow from dots once.
    @State private var grow: Double = 0
    /// Resets on end *and* on cancel, so a stolen touch still finishes the scrub.
    @GestureState private var isDragging = false

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @DSThemed private var theme

    // MARK: Init

    /// - Parameters:
    ///   - samples: Loudness over the clip, oldest first. Any scale; negative
    ///     values count by their size. A few hundred is plenty.
    ///   - progress: The playhead, `0...1`. Out-of-range values are drawn clamped.
    ///   - duration: The clip's length in seconds, for VoiceOver ("0:21 of 0:42")
    ///     and its step. `nil` reads a percentage.
    ///   - accent: Colour of the played part and the playhead. Defaults to the theme accent.
    ///   - accessibilityLabel: What VoiceOver calls it ("Voice message").
    ///   - onSeek: Runs once with the new position when a scrub ends or VoiceOver
    ///     adjusts it. Seek your player here.
    public init(
        _ samples: [Double],
        progress: Binding<Double>,
        duration: TimeInterval? = nil,
        accent: Color? = nil,
        accessibilityLabel: String = "Waveform",
        onSeek: ((Double) -> Void)? = nil
    ) {
        self.samples = samples
        self._progress = progress
        self.duration = duration
        self.accent = accent
        self.accessibilityLabelText = accessibilityLabel
        self.onSeek = onSeek
    }

    // MARK: Body

    public var body: some View {
        let resolvedAccent = accent ?? theme.accent
        let fill = scrub ?? DSWaveformLogic.clamped(progress)

        DSWaveformBars(
            samples: samples,
            fill: fill,
            grow: grow,
            swell: scrub != nil && !reduceMotion ? 1 : 0,
            fingerX: fingerX,
            playedColor: resolvedAccent,
            restColor: theme.palette.textTertiary
        )
        .frame(height: Metrics.height)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .leading) {
            Capsule(style: .continuous)
                .fill(resolvedAccent)
                .frame(width: Metrics.playheadWidth, height: Metrics.height)
                .offset(x: width * CGFloat(fill) - Metrics.playheadWidth / 2)
                .opacity(scrub != nil ? 1 : 0)
                .animation(DSAnimation.micro, value: scrub != nil)
                .allowsHitTesting(false)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .contentShape(Rectangle())
        .gesture(dragGesture, including: isEnabled ? .all : .none)
        .environment(\.layoutDirection, .leftToRight)
        .opacity(isEnabled ? 1 : Metrics.disabledOpacity)
        .onAppear {
            if reduceMotion { grow = 1 } else { withAnimation(DSAnimation.springSmooth) { grow = 1 } }
        }
        .onChange(of: isDragging) { _, dragging in
            // A touch taken away without `onEnded` (a scroll, the system).
            if !dragging, scrub != nil { finish() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabelText)
        .accessibilityValue(DSWaveformLogic.accessibilityValue(progress: fill, duration: duration))
        .accessibilityAdjustableAction { direction in
            guard isEnabled else { return }
            switch direction {
            case .increment: adjust(by: 1)
            case .decrement: adjust(by: -1)
            @unknown default: break
            }
        }
    }

    // MARK: Gesture

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { gesture in
                guard isEnabled, let target = DSWaveformLogic.progress(atX: gesture.location.x, width: width) else {
                    return
                }
                fingerX = gesture.location.x
                if scrub == nil {
                    DSHapticEngine.shared.fire(feedback.begin(at: target))
                } else if let haptic = feedback.haptic(for: target) {
                    DSHapticEngine.shared.fire(haptic)
                }
                withAnimation(reduceMotion ? nil : DSAnimation.interactive) { scrub = target }
                if progress != target { progress = target }
            }
            .onEnded { _ in
                if scrub != nil { finish() }
            }
    }

    /// The finger lifted: hand the position to the binding and to `onSeek`.
    private func finish() {
        guard let position = scrub else { return }
        feedback.reset()
        withAnimation(reduceMotion ? nil : DSAnimation.springSmooth) { scrub = nil }
        if progress != position { progress = position }
        onSeek?(position)
    }

    /// The VoiceOver adjustable action.
    private func adjust(by direction: Int) {
        let current = DSWaveformLogic.clamped(progress)
        let target = DSWaveformLogic.adjusted(current, direction: direction, duration: duration)
        guard target != current else { return }
        progress = target
        DSHapticEngine.shared.fire(.selection)
        onSeek?(target)
    }
}

// MARK: - Bars

/// The bars, painted twice: the rest tone everywhere, then the accent clipped
/// at `fill`. `Animatable`, so the entrance, the loupe and a VoiceOver step
/// interpolate frame by frame.
private struct DSWaveformBars: View, Animatable {
    let samples: [Double]
    // `nonisolated`: `View` makes the type main-actor, while SwiftUI's animation
    // engine reads `Animatable` off the main actor (an error in Swift 6 mode).
    nonisolated var fill: Double
    nonisolated var grow: Double
    nonisolated var swell: Double
    let fingerX: CGFloat
    let playedColor: Color
    let restColor: Color

    nonisolated var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
        get { AnimatablePair(fill, AnimatablePair(grow, swell)) }
        set {
            fill = newValue.first
            grow = newValue.second.first
            swell = newValue.second.second
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let rects = Self.rects(
                samples: samples,
                size: proxy.size,
                grow: grow,
                swell: swell,
                fingerX: fingerX
            )
            let fillWidth = proxy.size.width * CGFloat(DSWaveformLogic.clamped(fill))
            let played = playedColor
            let rest = restColor
            Canvas { context, size in
                var bars = Path()
                for rect in rects {
                    bars.addRoundedRect(
                        in: rect,
                        cornerSize: CGSize(width: rect.width / 2, height: rect.width / 2),
                        style: .continuous
                    )
                }
                context.fill(bars, with: .color(rest))
                var playedPart = context
                playedPart.clip(to: Path(CGRect(x: 0, y: 0, width: fillWidth, height: size.height)))
                playedPart.fill(bars, with: .color(played))
            }
        }
        .accessibilityHidden(true)
    }

    /// Every bar's rectangle, centred vertically, spread evenly over the width.
    private static func rects(samples: [Double], size: CGSize, grow: Double, swell: Double, fingerX: CGFloat) -> [CGRect] {
        let count = DSWaveformLogic.barCount(width: size.width, barWidth: Metrics.barWidth, gap: Metrics.barGap)
        guard count > 0 else { return [] }
        let levels = DSWaveformLogic.levels(from: samples, count: count)
        let pitch = size.width / CGFloat(count)
        // Room above the tallest bar for the loupe.
        let maxHeight = size.height / CGFloat(1 + DSWaveformLogic.maxSwell)
        return levels.enumerated().map { index, level in
            let center = (CGFloat(index) + 0.5) * pitch
            let weight = swell * DSWaveformLogic.swell(distance: center - fingerX, radius: Metrics.loupeRadius)
            let height = DSWaveformLogic.barHeight(
                level: level,
                maxHeight: maxHeight,
                minHeight: Metrics.minBarHeight,
                grow: grow,
                swell: weight
            )
            return CGRect(
                x: center - Metrics.barWidth / 2,
                y: (size.height - height) / 2,
                width: Metrics.barWidth,
                height: height
            )
        }
    }
}

// MARK: - Preview

#if DEBUG
/// A speech-like envelope: syllables in phrases, with pauses.
private let previewSamples: [Double] = (0..<160).map { index -> Double in
    let t = Double(index)
    let phrase: Double = max(0, sin(t / 9))
    let syllable: Double = abs(sin(t * 0.9) * cos(t * 0.37))
    return phrase * (0.35 + 0.65 * syllable)
}

private struct DSWaveformPreviewHost: View {
    @State private var theme = DSTheme()
    @State private var message: Double = 0.35
    @State private var episode: Double = 0.6
    @State private var locked: Double = 0.5

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.xl) {
                DSPreviewThemeDots(theme: theme)

                DSCard {
                    HStack(spacing: DSSpacing.sm) {
                        Image(systemName: "play.fill").foregroundStyle(DSColors.primary)
                        DSWaveform(previewSamples, progress: $message, duration: 42, accessibilityLabel: "Voice message")
                        Text(DSWaveformLogic.timeString(message * 42)).ds(.numeric, color: DSColors.textSecondary)
                    }
                }

                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.sm) {
                        Text("Episode 12").ds(.title3)
                        DSWaveform(Array(previewSamples.reversed()), progress: $episode, duration: 3_120,
                                   accent: DSColors.secondary, accessibilityLabel: "Episode")
                        DSWaveform([], progress: $locked).disabled(true)
                    }
                }
            }
            .dsScreenPadding()
            .padding(.vertical, DSSpacing.xl)
        }
        .dsBackdrop()
        .dsTheme(theme)
    }
}

#Preview("Waveform — Light") {
    DSWaveformPreviewHost().preferredColorScheme(.light)
}

#Preview("Waveform — Dark") {
    DSWaveformPreviewHost().preferredColorScheme(.dark)
}
#endif
