import SwiftUI

// MARK: - Design System Ruler Picker
// A value picked on a tape of ticks that slides under a fixed needle: body
// weight and height in onboarding, a tip percentage, a temperature, a zoom
// level, a measurement. DSSlider maps the whole range onto the width of the
// screen, so 30–200 kg in tenths can't be hit precisely; a ruler shows only the
// neighbourhood of the value, one notch every few points, and the range can be
// as long as it needs to be.
//
// Drag the tape and it follows the finger 1:1; the needle never moves. Let go
// and it glides on with the flick's momentum (SwiftUI's predicted end of the
// drag), then springs onto the nearest notch. A `.selection` tick lands on every
// notch that passes the needle while the finger is down, and a firm `.rigid`
// detent when the tape reaches either end. Minor, half and major ticks repeat
// every 1, 5 and 10 notches, and every major tick is labelled.
//
// The ruler is one adjustable element for VoiceOver (swipe up or down for one
// notch). It always reads left to right, like a physical ruler, in every
// layout direction.
//
// Technique: the tape is drawn in a `Canvas` from one animatable value (the
// value under the needle), so a settle is a single spring and only the ticks
// on screen are drawn. The pattern is the familiar "scale picker" of fitness
// onboarding flows; the momentum uses `DragGesture.Value.predictedEndTranslation`
// as described in Apple's "Composing SwiftUI gestures". Original implementation.

// MARK: - Metrics

private enum Metrics {
    /// Distance between two notches: DSSpacing.xs (8) + xxxs (2) = 10.
    static let tickSpacing: CGFloat = DSSpacing.xs + DSSpacing.xxxs
    static let tickWidth: CGFloat = DSSpacing.xxxs
    static let minorHeight: CGFloat = DSSpacing.sm
    static let midHeight: CGFloat = DSSpacing.md + DSSpacing.xxs
    static let majorHeight: CGFloat = DSSpacing.xl + DSSpacing.xxs
    /// The needle stands a little taller than a major tick.
    static let needleWidth: CGFloat = DSSpacing.xxs
    static let needleHeight: CGFloat = DSSpacing.xxxl
    /// The band the ticks hang in, and the gap to their labels.
    static let tapeHeight: CGFloat = DSSpacing.xxxl
    static let labelGap: CGFloat = DSSpacing.xs
    /// The labels' row: tall enough for `caption1`.
    static let labelHeight: CGFloat = DSSpacing.lg
    /// How far each edge fades out.
    static let fade: CGFloat = DSSpacing.massive
    static let disabledOpacity: Double = 0.5
}

// MARK: - Logic

/// The rules behind `DSRulerPicker`: where each notch sits relative to the
/// needle, which ticks are on screen and how tall, the value a drag or a flick
/// means, and the label under a major tick. Pure and free of view state, so it
/// is unit-tested without rendering.
struct DSRulerPickerLogic: Equatable {
    /// Notches every `step` from the lower bound (always stepped).
    let scale: DSSliderScale
    /// Points between two notches.
    let spacing: CGFloat

    enum TickKind: Equatable { case minor, mid, major }

    struct Tick: Equatable {
        let value: Double
        let kind: TickKind
        /// Horizontal distance from the needle; negative is to its left.
        let offset: CGFloat
    }

    /// A major tick every this many notches, a half-height one halfway.
    static let majorEvery = 10
    static let midEvery = 5
    /// Upper limit on the notch index, so a range far too long for its step
    /// can never overflow `Int`.
    private static let maxIndex: Double = 1e12

    /// - Parameter step: Notch spacing. Zero, negative or non-finite means 1.
    init(bounds: ClosedRange<Double>, step: Double, spacing: CGFloat) {
        let step = step.isFinite && step > 0 ? step : 1
        self.scale = DSSliderScale(bounds: bounds, step: step)
        self.spacing = spacing > 0 ? spacing : 1
    }

    var step: Double { scale.step ?? 1 }

    // MARK: Dragging

    /// The value under the needle `translation` points after a drag that
    /// started at `start`. Dragging left brings higher values under the needle.
    /// Clamped into the bounds, not snapped: the tape follows the finger.
    func value(from start: Double, translation: CGFloat) -> Double {
        guard translation.isFinite else { return scale.clamped(start) }
        return scale.clamped(scale.clamped(start) - Double(translation / spacing) * step)
    }

    /// How long the finger may rest before lifting and still flick. A touch
    /// that stops moving sends no more drag updates, so SwiftUI's prediction
    /// keeps the speed of the last movement; past this pause it is stale.
    static let flickWindow: TimeInterval = 0.08

    /// Where the tape comes to rest after a release: the flick carried on to
    /// SwiftUI's predicted end of the drag, then onto the nearest notch. When
    /// the finger rested for `flickWindow` or longer before lifting, there is
    /// no flick: the tape snaps where the finger left it.
    func restingValue(
        from start: Double,
        translation: CGFloat,
        predictedTranslation: CGFloat,
        restBeforeLift: TimeInterval = 0
    ) -> Double {
        let flicked = restBeforeLift.isFinite && restBeforeLift < Self.flickWindow
        return scale.snapped(value(from: start, translation: flicked ? predictedTranslation : translation))
    }

    /// Horizontal distance from the needle to `value` while `display` is under it.
    func offset(of value: Double, display: Double) -> CGFloat {
        CGFloat((value - display) / step) * spacing
    }

    // MARK: Ticks

    /// The last notch index, counted from the lower bound.
    private var lastIndex: Int {
        Int(min((scale.span / step + 1e-9).rounded(.down), Self.maxIndex))
    }

    /// Whether the upper bound falls between notches (`0...10` by `3`): it then
    /// gets a tick of its own, since the tape can stop there.
    private var upperIsOffGrid: Bool {
        let last = scale.lower + Double(lastIndex) * step
        return !scale.isSame(last, scale.upper)
    }

    /// A notch's kind, counted in whole steps from zero rather than from the
    /// lower bound, so `35...200` still has its major ticks on 40, 50, 60. When
    /// the lower bound isn't a multiple of the step, it counts from the bound.
    func kind(ofNotch index: Int) -> TickKind {
        let fromZero = scale.lower / step + Double(index)
        let rounded = fromZero.rounded()
        let count: Int
        if abs(fromZero - rounded) < 1e-6, abs(rounded) < Self.maxIndex {
            count = Int(rounded)
        } else {
            count = index
        }
        if count % Self.majorEvery == 0 { return .major }
        if count % Self.midEvery == 0 { return .mid }
        return .minor
    }

    /// Every tick within `halfWidth` points of the needle (plus one notch of
    /// slack each side), left to right. Nothing is drawn past either bound.
    func ticks(display: Double, halfWidth: CGFloat) -> [Tick] {
        guard halfWidth.isFinite, halfWidth >= 0 else { return [] }
        let display = scale.clamped(display)
        let center = (display - scale.lower) / step
        let reach = Double(halfWidth / spacing) + 1
        let first = max(0, (center - reach).rounded(.down))
        let last = min(Double(lastIndex), (center + reach).rounded(.up))
        guard first <= last else { return [] }

        var ticks = (Int(first)...Int(last)).map { index in
            let value = scale.lower + Double(index) * step
            return Tick(value: value, kind: kind(ofNotch: index), offset: offset(of: value, display: display))
        }
        if upperIsOffGrid {
            let edge = offset(of: scale.upper, display: display)
            if abs(edge) <= halfWidth + spacing {
                ticks.append(Tick(value: scale.upper, kind: .minor, offset: edge))
            }
        }
        return ticks
    }

    /// The number under a major tick, with as many decimals as the step needs
    /// and no trailing zeros ("40", "2.5", "36.5").
    func label(for value: Double, locale: Locale = .current) -> String {
        value.formatted(.number.precision(.fractionLength(0...fractionDigits)).locale(locale))
    }

    private var fractionDigits: Int {
        var remainder = step
        var digits = 0
        while digits < 6, abs(remainder - remainder.rounded()) > 1e-9 {
            remainder *= 10
            digits += 1
        }
        return digits
    }
}

/// The haptic beat of a drag: one `.selection` per new notch under the needle,
/// one `.rigid` on arriving at either end (instead of the tick, never both).
struct DSRulerPickerFeedback: Equatable {
    private(set) var lastNotch: Double?
    private(set) var atBound = false

    /// Seeds the state where the tape rests at touch-down, so grabbing it is silent.
    mutating func begin(notch: Double, atBound: Bool) {
        lastNotch = notch
        self.atBound = atBound
    }

    mutating func haptic(for notch: Double, atBound nowAtBound: Bool) -> DSHapticStyle? {
        let arrived = nowAtBound && !atBound
        atBound = nowAtBound
        let moved = lastNotch != notch
        lastNotch = notch
        if arrived { return .rigid }
        return moved ? .selection : nil
    }

    mutating func reset() {
        lastNotch = nil
        atBound = false
    }
}

// MARK: - DSRulerPicker

/// A value picked on a ruler: a tape of ticks you drag under a fixed needle.
///
///     DSRulerPicker(value: $weight, in: 30...200, step: 0.1, accessibilityLabel: "Weight")
///     DSRulerPicker(value: $height, in: 120...220, accessibilityLabel: "Height")
///
/// Drag or flick the tape; it settles on the nearest notch with a spring. Every
/// notch that passes the needle ticks, and the ends give a firm detent. Minor,
/// half and major ticks repeat every 1, 5 and 10 steps, and major ticks are
/// labelled. The ruler draws no read-out of the value: show it above, in your
/// own units. VoiceOver reads the value and adjusts it with swipe up and down.
public struct DSRulerPicker: View {

    // MARK: Configuration

    @Binding private var value: Double
    private let logic: DSRulerPickerLogic
    private let accent: Color?
    private let accessibilityLabelText: String

    // MARK: State

    /// The value under the needle, unsnapped while dragging. Animated on a
    /// settle, so the tape glides there in one spring.
    @State private var display: Double
    /// Where the current drag started, `nil` between drags.
    @State private var dragStart: Double?
    /// When the finger last moved, to tell a flick from a rest-then-lift.
    @State private var lastMove: Date?
    @State private var feedback = DSRulerPickerFeedback()
    @State private var width: CGFloat = 0
    /// Resets on end *and* on cancel, so a stolen touch still settles.
    @GestureState private var isDragging = false

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @DSThemed private var theme

    // MARK: Init

    /// - Parameters:
    ///   - value: The bound value. Kept inside `bounds` and on a notch: an
    ///     out-of-range value is clamped and written back.
    ///   - bounds: The allowed range. Both ends must be finite.
    ///   - step: Distance between two notches, counted from the lower bound.
    ///     Defaults to `1`; zero, negative or non-finite means `1`.
    ///   - accent: Colour of the needle. Defaults to the theme accent.
    ///   - accessibilityLabel: What VoiceOver calls the ruler ("Weight").
    public init(
        value: Binding<Double>,
        in bounds: ClosedRange<Double>,
        step: Double = 1,
        accent: Color? = nil,
        accessibilityLabel: String = "Ruler"
    ) {
        self._value = value
        let logic = DSRulerPickerLogic(bounds: bounds, step: step, spacing: Metrics.tickSpacing)
        self.logic = logic
        self.accent = accent
        self.accessibilityLabelText = accessibilityLabel
        self._display = State(initialValue: logic.scale.snapped(value.wrappedValue))
    }

    // MARK: Body

    public var body: some View {
        DSRulerTape(
            display: display,
            logic: logic,
            tickColor: theme.palette.textTertiary,
            majorColor: theme.palette.textSecondary,
            labelColor: theme.palette.textSecondary
        )
        .frame(height: Metrics.tapeHeight + Metrics.labelGap + Metrics.labelHeight)
        .frame(maxWidth: .infinity)
        .mask { fadeMask }
        .overlay(alignment: .top) {
            Capsule(style: .continuous)
                .fill(accent ?? theme.accent)
                .frame(width: Metrics.needleWidth, height: Metrics.needleHeight)
                .dsShadow(.sm)
                .allowsHitTesting(false)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .contentShape(Rectangle())
        .gesture(dragGesture, including: isEnabled ? .all : .none)
        .environment(\.layoutDirection, .leftToRight)
        .opacity(isEnabled ? 1 : Metrics.disabledOpacity)
        .onAppear { normalize() }
        .onChange(of: value) { follow() }
        .onChange(of: logic) { normalize() }
        .onChange(of: isDragging) { _, dragging in
            // A touch taken away without `onEnded` (a scroll, the system).
            if !dragging, dragStart != nil { settle(at: logic.scale.snapped(display)) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabelText)
        .accessibilityValue(logic.scale.accessibilityValue(value))
        .accessibilityAdjustableAction { direction in
            guard isEnabled else { return }
            switch direction {
            case .increment: adjust(by: 1)
            case .decrement: adjust(by: -1)
            @unknown default: break
            }
        }
    }

    /// Both edges fade out, so the tape reads as running on past the screen.
    private var fadeMask: some View {
        let fraction = width > 0 ? min(Metrics.fade / width, 0.5) : 0
        return LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: .black, location: fraction),
                .init(color: .black, location: 1 - fraction),
                .init(color: .clear, location: 1)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    // MARK: Gesture

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: DSSpacing.xxs)
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { gesture in
                guard isEnabled else { return }
                if dragStart == nil { begin() }
                guard let start = dragStart else { return }
                lastMove = gesture.time
                display = logic.value(from: start, translation: gesture.translation.width)
                let notch = logic.scale.snapped(display)
                if notch != value { value = notch }
                fire(feedback.haptic(for: notch, atBound: logic.scale.isAtBound(notch)))
            }
            .onEnded { gesture in
                guard let start = dragStart else { return }
                let target = logic.restingValue(
                    from: start,
                    translation: gesture.translation.width,
                    predictedTranslation: gesture.predictedEndTranslation.width,
                    restBeforeLift: lastMove.map { gesture.time.timeIntervalSince($0) } ?? 0
                )
                // A flick that carries the tape on to an end lands on its detent.
                fire(feedback.haptic(for: target, atBound: logic.scale.isAtBound(target)))
                settle(at: target)
            }
    }

    private func begin() {
        let notch = logic.scale.snapped(display)
        dragStart = display
        feedback.begin(notch: notch, atBound: logic.scale.isAtBound(notch))
    }

    /// Glides the tape onto `target` and ends the drag.
    private func settle(at target: Double) {
        dragStart = nil
        lastMove = nil
        feedback.reset()
        withAnimation(reduceMotion ? DSAnimation.fast : DSAnimation.springSmooth) { display = target }
        if value != target { value = target }
    }

    /// The VoiceOver adjustable action: one notch, with a tick.
    private func adjust(by direction: Int) {
        let target = logic.scale.adjusted(value, direction: direction)
        guard target != value else { return }
        withAnimation(reduceMotion ? nil : DSAnimation.springSnappy) { display = target }
        value = target
        DSHapticEngine.shared.fire(.selection)
    }

    private func fire(_ haptic: DSHapticStyle?) {
        if let haptic { DSHapticEngine.shared.fire(haptic) }
    }

    // MARK: Binding

    /// Someone else changed the value: snap it, and spring the tape there.
    private func follow() {
        guard dragStart == nil else { return }
        let snapped = logic.scale.snapped(value)
        if snapped != value { value = snapped; return }
        guard !logic.scale.isSame(snapped, display) else { return }
        withAnimation(reduceMotion ? nil : DSAnimation.springSmooth) { display = snapped }
    }

    /// Keeps the bound value inside the bounds and on a notch.
    private func normalize() {
        let snapped = logic.scale.snapped(value)
        if snapped != value { value = snapped }
        if dragStart == nil, !logic.scale.isSame(snapped, display) { display = snapped }
    }
}

// MARK: - Tape

/// The ticks and labels around `display`, which is the only thing that moves.
/// `Animatable`, so a settle interpolates `display` and the canvas redraws each
/// frame instead of jumping.
private struct DSRulerTape: View, Animatable {
    // `nonisolated`: `View` makes the type main-actor, while SwiftUI's animation
    // engine reads `Animatable` off the main actor (an error in Swift 6 mode).
    nonisolated var display: Double
    let logic: DSRulerPickerLogic
    let tickColor: Color
    let majorColor: Color
    let labelColor: Color

    nonisolated var animatableData: Double {
        get { display }
        set { display = newValue }
    }

    @Environment(\.locale) private var locale

    var body: some View {
        GeometryReader { proxy in
            let half = proxy.size.width / 2
            let ticks = logic.ticks(display: display, halfWidth: half)
            let marks = ticks.map { tick in
                DSRulerMark(
                    rect: CGRect(
                        x: half + tick.offset - Metrics.tickWidth / 2,
                        y: 0,
                        width: Metrics.tickWidth,
                        height: Self.height(of: tick.kind)
                    ),
                    color: tick.kind == .minor ? tickColor : majorColor
                )
            }
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    for mark in marks {
                        context.fill(
                            Path(roundedRect: mark.rect, cornerRadius: mark.rect.width / 2),
                            with: .color(mark.color)
                        )
                    }
                }
                .frame(height: Metrics.tapeHeight)

                ForEach(ticks.filter { $0.kind == .major }, id: \.value) { tick in
                    Text(logic.label(for: tick.value, locale: locale))
                        .ds(.caption1, color: labelColor)
                        .monospacedDigit()
                        .fixedSize()
                        .position(
                            x: half + tick.offset,
                            y: Metrics.tapeHeight + Metrics.labelGap + Metrics.labelHeight / 2
                        )
                }
            }
        }
        .accessibilityHidden(true)
    }

    private static func height(of kind: DSRulerPickerLogic.TickKind) -> CGFloat {
        switch kind {
        case .minor: Metrics.minorHeight
        case .mid: Metrics.midHeight
        case .major: Metrics.majorHeight
        }
    }
}

/// One tick, ready to paint: worked out before the canvas closure runs.
private struct DSRulerMark {
    let rect: CGRect
    let color: Color
}

// MARK: - Preview

#if DEBUG
private struct DSRulerPickerPreviewHost: View {
    @State private var theme = DSTheme()
    @State private var weight: Double = 68.4
    @State private var height: Double = 172
    @State private var tip: Double = 18
    @State private var locked: Double = 50

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.xl) {
                DSPreviewThemeDots(theme: theme)

                DSCard {
                    VStack(spacing: DSSpacing.md) {
                        Text(weight.formatted(.number.precision(.fractionLength(1))) + " kg")
                            .ds(.displayMedium)
                        DSRulerPicker(value: $weight, in: 30...200, step: 0.1, accessibilityLabel: "Weight")
                    }
                }

                DSCard {
                    VStack(spacing: DSSpacing.md) {
                        Text("\(Int(height)) cm").ds(.title2)
                        DSRulerPicker(value: $height, in: 120...220, accessibilityLabel: "Height")
                    }
                }

                DSCard {
                    VStack(spacing: DSSpacing.md) {
                        Text("Tip \(Int(tip))%").ds(.title3)
                        DSRulerPicker(value: $tip, in: 0...30, accent: DSColors.secondary, accessibilityLabel: "Tip")
                        DSRulerPicker(value: $locked, in: 0...100, accessibilityLabel: "Disabled")
                            .disabled(true)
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

#Preview("Ruler Picker — Light") {
    DSRulerPickerPreviewHost().preferredColorScheme(.light)
}

#Preview("Ruler Picker — Dark") {
    DSRulerPickerPreviewHost().preferredColorScheme(.dark)
}
#endif
