import SwiftUI

// MARK: - Design System Compare Slider
// Two versions of the same thing, one over the other, split by a handle you
// drag: before and after a photo filter or an edit, a room before and after a
// renovation, progress photos, an old map and a new one, a design and its
// build. DSFlipCard shows two faces one at a time; DSSegmentedControl swaps
// whole views. Neither lets you compare a detail at the same spot, which is
// the point of a before/after.
//
// `before` is drawn on the left, cut off at the handle; `after` fills the rest.
// Tap anywhere and the handle springs there; drag sideways and it follows the
// finger. A vertical drag is left alone, so the slider sits in a scrolling
// screen without trapping the scroll. Small glass labels name each side and
// fade out as their side gets too narrow to hold them.
//
// Haptics: a `.selection` tick when the finger catches the handle and when it
// crosses the middle (back to an even split), a firm `.rigid` detent on
// arriving at either end. VoiceOver sees one adjustable element that reads how
// much of each side shows ("Before 60 percent, After 40 percent") and moves
// in tenths.
//
// Technique: `before` is masked to a leading rectangle as wide as the
// position, so both views keep their own layout and only the cut moves. The
// geometry always runs left to right, while your content keeps its own layout
// direction. The rules (touch to position, the axis lock, label fades, the
// spoken value, the VoiceOver step and the haptic beat) are a pure, unit-tested
// `DSCompareSliderLogic` and `DSCompareSliderFeedback`. The look is the
// familiar before/after image slider; original implementation.

// MARK: - Metrics

private enum Metrics {
    /// The divider line (DSSpacing.xxxs, 2).
    static let lineWidth: CGFloat = DSSpacing.xxxs
    /// The round handle on the line (DSSpacing.xxxl, 40).
    static let handleSize: CGFloat = DSSpacing.xxxl
    /// How much the handle lifts while the finger owns it.
    static let grabbedScale: CGFloat = 1.12
    /// Where the side labels sit, in from the corners.
    static let labelInset: CGFloat = DSSpacing.sm
    static let disabledOpacity: Double = 0.5
}

// MARK: - Logic

/// The rules behind `DSCompareSlider`: where a touch lands, which way a drag
/// goes, the side labels, the spoken value and the VoiceOver step. Pure and
/// free of view state, so it is unit-tested without rendering.
enum DSCompareSliderLogic {
    /// A side label is gone below the first share and fully shown from the
    /// second, so it never sits half outside its side.
    static let labelFade: ClosedRange<Double> = 0.12...0.24
    /// One VoiceOver swipe: a tenth.
    static let step: Double = 0.1

    enum Side: Equatable { case before, after }

    /// `position` limited to `0...1`. NaN is an even split.
    static func clamped(_ position: Double) -> Double {
        guard !position.isNaN else { return 0.5 }
        return min(max(position, 0), 1)
    }

    /// The position under a touch at `x`. `nil` until the slider is measured.
    static func position(atX x: CGFloat, width: CGFloat) -> Double? {
        guard width.isFinite, width > 0, x.isFinite else { return nil }
        return clamped(Double(x / width))
    }

    /// Whether a drag that has moved `translation` is sideways (it drives the
    /// handle) rather than up or down (it belongs to a scroll). Decided once
    /// per drag. A perfectly diagonal start counts as sideways.
    static func isHorizontal(_ translation: CGSize) -> Bool {
        abs(translation.width) >= abs(translation.height)
    }

    /// How much of `side` shows at `position`, `0...1`.
    static func share(of side: Side, at position: Double) -> Double {
        let position = clamped(position)
        return side == .before ? position : 1 - position
    }

    /// The opacity of `side`'s label at `position`: 0 while its side is
    /// narrower than `labelFade`'s lower bound, 1 from its upper bound.
    static func labelOpacity(_ side: Side, at position: Double) -> Double {
        let share = share(of: side, at: position)
        let fraction = (share - labelFade.lowerBound) / (labelFade.upperBound - labelFade.lowerBound)
        return min(max(fraction, 0), 1)
    }

    static func isAtEnd(_ position: Double) -> Bool {
        position <= 1e-9 || position >= 1 - 1e-9
    }

    /// Whether moving from `old` to `new` reaches or passes the middle. Leaving
    /// the middle doesn't count, so resting on it is silent.
    static func crossesMiddle(from old: Double, to new: Double) -> Bool {
        (old < 0.5 && new >= 0.5) || (old > 0.5 && new <= 0.5)
    }

    // MARK: VoiceOver

    /// "Before 60 percent, After 40 percent". The two always add up to 100.
    static func accessibilityValue(position: Double, beforeLabel: String, afterLabel: String) -> String {
        let before = Int((clamped(position) * 100).rounded())
        return "\(beforeLabel) \(before) percent, \(afterLabel) \(100 - before) percent"
    }

    /// One VoiceOver swipe from `position` in `direction` (+1 shows more of
    /// `before`, −1 less): onto the next tenth, so 0.47 goes to 0.5 or 0.4.
    static func adjusted(_ position: Double, direction: Int) -> Double {
        let tenths = clamped(position) / step
        let next = direction >= 0 ? (tenths + 1e-9).rounded(.down) + 1 : (tenths - 1e-9).rounded(.up) - 1
        return clamped(next * step)
    }
}

/// The haptic beat of a drag: a tick when the finger catches the handle, a
/// tick on crossing the middle, a firm detent on arriving at either end,
/// nothing in between.
struct DSCompareSliderFeedback: Equatable {
    private(set) var last: Double?

    /// The finger caught the handle at `position`: always the catch tick.
    mutating func begin(at position: Double) -> DSHapticStyle {
        last = position
        return .selection
    }

    mutating func haptic(for position: Double) -> DSHapticStyle? {
        guard let old = last else {
            last = position
            return nil
        }
        defer { last = position }
        // Arriving at an end (from anywhere, the other end included) clicks;
        // resting on it doesn't.
        if DSCompareSliderLogic.isAtEnd(position), abs(position - old) > 1e-9 { return .rigid }
        if DSCompareSliderLogic.crossesMiddle(from: old, to: position) { return .selection }
        return nil
    }

    mutating func reset() { last = nil }
}

// MARK: - DSCompareSlider

/// Two versions of the same view split by a draggable handle: before and after
/// a filter, an edit, a renovation or a redesign.
///
///     DSCompareSlider(position: $split) {
///         Image("room-before").resizable().scaledToFill()
///     } after: {
///         Image("room-after").resizable().scaledToFill()
///     }
///     .frame(height: 280)
///
/// `before` shows left of the handle, `after` right of it. Tap to move the
/// handle there, drag sideways to slide it; a vertical drag scrolls the screen
/// instead. It fills the space it's offered, so give it a height or an aspect
/// ratio, and clips to `DSRadius.surface` corners.
public struct DSCompareSlider<Before: View, After: View>: View {

    // MARK: Configuration

    @Binding private var position: Double
    private let beforeLabel: String?
    private let afterLabel: String?
    private let accessibilityLabelText: String
    private let before: Before
    private let after: After

    // MARK: State

    @State private var width: CGFloat = 0
    /// Whether the current drag goes sideways; `nil` until it has moved.
    @State private var dragIsHorizontal: Bool?
    /// The finger owns the handle (drives the lift).
    @State private var isGrabbed = false
    @State private var feedback = DSCompareSliderFeedback()
    /// Resets on end *and* on cancel, so a touch the scroll view takes still
    /// releases the handle.
    @GestureState private var isDragging = false

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @DSThemed private var theme

    // MARK: Init

    /// - Parameters:
    ///   - position: How much of `before` shows, `0...1`, from the left edge.
    ///     Out-of-range values are drawn clamped.
    ///   - beforeLabel: The glass label over the left side. `nil` hides it
    ///     (VoiceOver still says "Before").
    ///   - afterLabel: The glass label over the right side. `nil` hides it.
    ///   - accessibilityLabel: What VoiceOver calls the slider ("Photo comparison").
    ///   - before: The earlier version, shown left of the handle.
    ///   - after: The later version, shown right of the handle.
    public init(
        position: Binding<Double>,
        beforeLabel: String? = "Before",
        afterLabel: String? = "After",
        accessibilityLabel: String = "Comparison",
        @ViewBuilder before: () -> Before,
        @ViewBuilder after: () -> After
    ) {
        self._position = position
        self.beforeLabel = beforeLabel
        self.afterLabel = afterLabel
        self.accessibilityLabelText = accessibilityLabel
        self.before = before()
        self.after = after()
    }

    // MARK: Body

    public var body: some View {
        let shown = DSCompareSliderLogic.clamped(position)

        ZStack {
            after
                .environment(\.layoutDirection, layoutDirection)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            before
                .environment(\.layoutDirection, layoutDirection)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .mask(alignment: .leading) {
                    Rectangle().frame(width: max(0, width * CGFloat(shown)))
                }
        }
        .overlay(alignment: .topLeading) {
            sideLabel(beforeLabel, opacity: DSCompareSliderLogic.labelOpacity(.before, at: shown))
        }
        .overlay(alignment: .topTrailing) {
            sideLabel(afterLabel, opacity: DSCompareSliderLogic.labelOpacity(.after, at: shown))
        }
        .overlay(alignment: .leading) {
            handle
                .offset(x: width * CGFloat(shown) - Metrics.handleSize / 2)
                .opacity(isEnabled ? 1 : Metrics.disabledOpacity)
                .allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius: DSRadius.surface, style: .continuous))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .local) { location in
            jump(toX: location.x)
        }
        .simultaneousGesture(dragGesture, including: isEnabled ? .all : .none)
        .environment(\.layoutDirection, .leftToRight)
        .onChange(of: isDragging) { _, dragging in
            // A touch taken away without `onEnded` (a scroll, the system).
            if !dragging { release() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabelText)
        .accessibilityValue(
            DSCompareSliderLogic.accessibilityValue(
                position: shown,
                beforeLabel: beforeLabel ?? "Before",
                afterLabel: afterLabel ?? "After"
            )
        )
        .accessibilityAdjustableAction { direction in
            guard isEnabled else { return }
            switch direction {
            case .increment: adjust(by: 1)
            case .decrement: adjust(by: -1)
            @unknown default: break
            }
        }
    }

    // MARK: Pieces

    /// The divider: a light line the full height with a round handle in the
    /// middle, lifted while the finger owns it.
    private var handle: some View {
        ZStack {
            Capsule(style: .continuous)
                .fill(theme.palette.textOnPrimary)
                .frame(width: Metrics.lineWidth)
                .frame(maxHeight: .infinity)
                .dsShadow(.sm)
            Circle()
                .fill(theme.palette.textOnPrimary)
                .frame(width: Metrics.handleSize, height: Metrics.handleSize)
                .overlay {
                    Image(systemName: "arrow.left.and.right")
                        .dsFont(.caption1)
                        .fontWeight(.semibold)
                        .foregroundStyle(theme.accent)
                }
                .scaleEffect(isGrabbed && !reduceMotion ? Metrics.grabbedScale : 1)
                .dsShadow(.md)
                .animation(reduceMotion ? nil : DSAnimation.springSnappy, value: isGrabbed)
        }
        .frame(width: Metrics.handleSize)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func sideLabel(_ text: String?, opacity: Double) -> some View {
        if let text {
            Text(text)
                .ds(.caption1, color: theme.ink)
                .lineLimit(1)
                .padding(.horizontal, DSSpacing.xs)
                .padding(.vertical, DSSpacing.xxs)
                .dsSurface(.glassThin, radius: DSRadius.chip)
                .padding(Metrics.labelInset)
                .opacity(opacity)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    // MARK: Gesture

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: DSSpacing.xs, coordinateSpace: .local)
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { gesture in
                guard isEnabled else { return }
                if dragIsHorizontal == nil {
                    dragIsHorizontal = DSCompareSliderLogic.isHorizontal(gesture.translation)
                }
                guard dragIsHorizontal == true,
                      let target = DSCompareSliderLogic.position(atX: gesture.location.x, width: width) else {
                    return
                }
                if !isGrabbed {
                    isGrabbed = true
                    DSHapticEngine.shared.fire(feedback.begin(at: target))
                } else if let haptic = feedback.haptic(for: target) {
                    DSHapticEngine.shared.fire(haptic)
                }
                withAnimation(reduceMotion ? nil : DSAnimation.interactive) { position = target }
            }
            .onEnded { _ in release() }
    }

    /// The drag ended or was taken away: drop the handle and re-arm.
    private func release() {
        dragIsHorizontal = nil
        guard isGrabbed else { return }
        isGrabbed = false
        feedback.reset()
    }

    /// A tap: the handle springs to the finger.
    private func jump(toX x: CGFloat) {
        guard isEnabled, !isGrabbed,
              let target = DSCompareSliderLogic.position(atX: x, width: width) else { return }
        DSHapticEngine.shared.fire(.selection)
        withAnimation(reduceMotion ? nil : DSAnimation.springSnappy) { position = target }
    }

    /// The VoiceOver adjustable action.
    private func adjust(by direction: Int) {
        let current = DSCompareSliderLogic.clamped(position)
        let target = DSCompareSliderLogic.adjusted(current, direction: direction)
        guard target != current else { return }
        DSHapticEngine.shared.fire(.selection)
        withAnimation(reduceMotion ? nil : DSAnimation.springSnappy) { position = target }
    }
}

// MARK: - Preview

#if DEBUG
/// A stand-in photo: a sky, a sun and two hills.
private struct DSComparePreviewScene: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [DSColors.info, DSColors.primary], startPoint: .top, endPoint: .bottom)
            Image(systemName: "sun.max.fill")
                .dsFont(.title1)
                .foregroundStyle(DSColors.warning)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(DSSpacing.xl)
            Image(systemName: "mountain.2.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(DSColors.success)
                .padding(.horizontal, DSSpacing.md)
        }
    }
}

private struct DSCompareSliderPreviewHost: View {
    @State private var theme = DSTheme()
    @State private var filter: Double = 0.5
    @State private var locked: Double = 0.3

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.xl) {
                DSPreviewThemeDots(theme: theme)

                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.sm) {
                        Text("Vivid filter").ds(.title3)
                        DSCompareSlider(position: $filter, beforeLabel: "Original", afterLabel: "Vivid",
                                        accessibilityLabel: "Filter comparison") {
                            DSComparePreviewScene().grayscale(1)
                        } after: {
                            DSComparePreviewScene()
                        }
                        .frame(height: DSSpacing.massive * 4)
                    }
                }

                DSCompareSlider(position: $locked, beforeLabel: nil, afterLabel: nil) {
                    DSColors.textTertiary
                } after: {
                    DSColors.secondary
                }
                .frame(height: DSSpacing.massive * 2)
                .disabled(true)
            }
            .dsScreenPadding()
            .padding(.vertical, DSSpacing.xl)
        }
        .dsBackdrop()
        .dsTheme(theme)
    }
}

#Preview("Compare Slider — Light") {
    DSCompareSliderPreviewHost().preferredColorScheme(.light)
}

#Preview("Compare Slider — Dark") {
    DSCompareSliderPreviewHost().preferredColorScheme(.dark)
}
#endif
