import SwiftUI

// MARK: - Design System Signature Pad
// A place to sign with a finger: accepting a delivery, a rental agreement, a
// consent or waiver form, a tab at a counter, an expense report. A flat wash
// with a signing line and a "×", ink that thickens when you slow down and
// thins when you flick, and a Clear button that appears once there is ink.
//
// The pad is a view over a value: `DSSignature` holds the strokes, so the app
// owns the state, can gate its Submit button on `isEmpty` or `inkLength`,
// undo the last stroke, save a draft (`Codable`) and export a transparent
// image for upload (`cgImage(color:scale:)`).
//
// Ink: each touch sample becomes a point with a width. The width eases toward
// a target set by the pen's speed (slow is thick, fast is thin), like a
// fountain pen, and the line between samples is smoothed with quadratic
// curves through the midpoints. All of that is pure, unit-tested
// `DSSignatureLogic` / `DSSignaturePen`. The stroke in progress lives in view
// state and reaches the binding once, when the finger lifts.
//
// Haptics: one `.soft` tick when ink first touches an empty pad; the Clear
// button fires its own. VoiceOver: one element ("Signature", "Empty" /
// "Signed") with a Clear action, and on iOS a direct-touch area, so a
// VoiceOver user double-taps, then signs with a finger. Original
// implementation of the familiar variable-width signature pad.

// MARK: - Metrics

private enum Metrics {
    /// The pad is at least this tall (DSSpacing.massive × 2.5, 160).
    static let minHeight: CGFloat = DSSpacing.massive * 2.5
    /// The signing line: 1 pt, half-strength tertiary.
    static let guideThickness: CGFloat = DSSpacing.xxxs / 2
    static let guideOpacity: Double = 0.5
    static let disabledOpacity: Double = 0.5
}

// MARK: - Model

/// One continuous line of ink: the points the finger passed through, in the
/// pad's coordinates (points, top-leading origin), each with its own width.
public struct DSSignatureStroke: Equatable, Sendable, Codable {
    /// Where the finger went, in order.
    public private(set) var points: [CGPoint]
    /// The ink width at each point. Same count as `points` when captured;
    /// readers tolerate a mismatch (decoded data) via `width(at:)`.
    private(set) var widths: [CGFloat]

    init(points: [CGPoint], widths: [CGFloat]) {
        self.points = points
        self.widths = widths
    }

    mutating func append(_ point: CGPoint, width: CGFloat) {
        points.append(point)
        widths.append(width)
    }

    /// The width at `index`, or the pen's resting width when it's missing.
    func width(at index: Int) -> CGFloat {
        guard widths.indices.contains(index), widths[index].isFinite, widths[index] > 0 else {
            return DSSignatureLogic.startWidth
        }
        return min(max(widths[index], DSSignatureLogic.minWidth), DSSignatureLogic.maxWidth)
    }
}

/// A signature: the strokes drawn on a `DSSignaturePad`, oldest first.
///
///     @State private var signature = DSSignature()
///     DSSignaturePad(signature: $signature)
///     DSButton("Accept") { upload(signature.cgImage(color: .black)) }
///         .disabled(signature.inkLength < 40)
public struct DSSignature: Equatable, Sendable, Codable {
    /// Every stroke, oldest first.
    public internal(set) var strokes: [DSSignatureStroke]

    /// An empty signature.
    public init() {
        strokes = []
    }

    /// No ink at all.
    public var isEmpty: Bool { strokes.isEmpty }

    /// How far the pen travelled, in points, over every stroke. A stray tap is
    /// 0; a short initial is around 100. Gate a Submit button on it to refuse
    /// a dot.
    public var inkLength: CGFloat { DSSignatureLogic.inkLength(of: strokes) }

    /// The box around the ink, including half the widest line, in the pad's
    /// coordinates. `.zero` when empty.
    public var bounds: CGRect { DSSignatureLogic.bounds(of: strokes) }

    /// Removes every stroke.
    public mutating func clear() {
        strokes.removeAll()
    }

    /// Removes the most recent stroke, if there is one.
    public mutating func undo() {
        if !strokes.isEmpty { strokes.removeLast() }
    }

    /// The ink alone, cropped to `bounds` plus a small margin, on a transparent
    /// background: ready to upload as a PNG. `nil` when empty.
    ///
    /// - Parameters:
    ///   - color: The ink colour in the image. Pass a fixed colour (usually
    ///     black): the image outlives the current theme and colour scheme.
    ///   - scale: Pixels per point. 3 keeps the edges crisp when printed.
    @MainActor
    public func cgImage(color: Color, scale: CGFloat = 3) -> CGImage? {
        guard !isEmpty else { return nil }
        let box = DSSignatureLogic.exportBox(for: bounds)
        guard box.width > 0, box.height > 0 else { return nil }
        let strokes = self.strokes
        let content = Canvas { context, _ in
            context.translateBy(x: -box.minX, y: -box.minY)
            DSSignatureRenderer.draw(strokes, in: &context, color: color)
        }
        .frame(width: box.width, height: box.height)
        let renderer = ImageRenderer(content: content)
        renderer.scale = scale.isFinite && scale > 0 ? scale : 1
        return renderer.cgImage
    }
}

// MARK: - Logic

/// The rules behind `DSSignaturePad`: the pen's width, smoothing, bounds, the
/// spoken value and the haptic beat. Pure, so it is unit-tested without
/// rendering.
enum DSSignatureLogic {
    /// The thinnest line, at speed (1.5 pt).
    static let minWidth: CGFloat = DSSpacing.xxxs * 0.75
    /// The thickest line, when the pen almost stops (5 pt).
    static let maxWidth: CGFloat = DSSpacing.xxs + DSSpacing.xxxs / 2
    /// A stroke starts between the two, so a tap leaves a modest dot.
    static let startWidth: CGFloat = (minWidth + maxWidth) / 2
    /// At this speed (points per second) or faster the line is thinnest.
    static let fastSpeed: Double = 1_200
    /// How much of the way to its target the width moves per sample, so a
    /// jittery speed still draws an even line.
    static let smoothing: CGFloat = 0.3
    /// Samples closer than this to the last point are dropped.
    static let minDistance: CGFloat = 1
    /// The shortest time between samples the speed is computed over, so two
    /// events in the same frame don't read as infinitely fast.
    static let minInterval: TimeInterval = 1.0 / 240
    /// Clear space around the ink in an exported image.
    static let exportPadding: CGFloat = DSSpacing.xs

    // MARK: Width

    /// The width the pen is heading for at `speed`: `maxWidth` at rest,
    /// `minWidth` at `fastSpeed` and beyond. Non-finite speeds are fast.
    static func targetWidth(speed: Double) -> CGFloat {
        guard speed.isFinite else { return minWidth }
        let t = min(max(speed / fastSpeed, 0), 1)
        return maxWidth - (maxWidth - minWidth) * CGFloat(t)
    }

    /// The next sample's width: `previous` eased toward the speed's target,
    /// always within `minWidth...maxWidth`.
    static func nextWidth(previous: CGFloat, speed: Double) -> CGFloat {
        let previous = previous.isFinite ? min(max(previous, minWidth), maxWidth) : startWidth
        let next = previous + (targetWidth(speed: speed) - previous) * smoothing
        return min(max(next, minWidth), maxWidth)
    }

    // MARK: Geometry

    /// `point` kept inside a pad of `size`, so no ink sits where it can't be
    /// seen (or exported). Non-finite coordinates land on the origin.
    static func clamped(_ point: CGPoint, to size: CGSize) -> CGPoint {
        func clamp(_ value: CGFloat, _ upper: CGFloat) -> CGFloat {
            guard value.isFinite else { return 0 }
            return min(max(value, 0), max(upper, 0))
        }
        return CGPoint(x: clamp(point.x, size.width), y: clamp(point.y, size.height))
    }

    static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(b.x - a.x, b.y - a.y)
    }

    /// The pen's travel over every stroke.
    static func inkLength(of strokes: [DSSignatureStroke]) -> CGFloat {
        strokes.reduce(0) { total, stroke in
            zip(stroke.points, stroke.points.dropFirst()).reduce(total) { $0 + distance($1.0, $1.1) }
        }
    }

    /// The box around every point, grown by half the widest line. `.zero`
    /// with no points.
    static func bounds(of strokes: [DSSignatureStroke]) -> CGRect {
        var box = CGRect.null
        for stroke in strokes {
            for (index, point) in stroke.points.enumerated() {
                let half = stroke.width(at: index) / 2
                box = box.union(CGRect(x: point.x - half, y: point.y - half, width: half * 2, height: half * 2))
            }
        }
        return box.isNull ? .zero : box
    }

    /// The crop of an exported image: the ink's bounds plus `exportPadding`,
    /// snapped outward to whole points.
    static func exportBox(for bounds: CGRect) -> CGRect {
        guard bounds.width > 0 || bounds.height > 0 else { return .zero }
        return bounds.insetBy(dx: -exportPadding, dy: -exportPadding).integral
    }

    // MARK: Smoothing

    /// One piece of a stroke to draw: a straight line (`control == nil`) or a
    /// quadratic curve, at one width. A piece whose start and end are equal is a dot.
    struct Segment: Equatable {
        var start: CGPoint
        var control: CGPoint?
        var end: CGPoint
        var width: CGFloat
    }

    /// The pieces of `stroke`: a dot for a single point; otherwise a line to
    /// the first midpoint, a curve through each inner point from midpoint to
    /// midpoint, and a line from the last midpoint to the end. The curve
    /// passes near each sample without the corners a polyline has.
    static func segments(of stroke: DSSignatureStroke) -> [Segment] {
        let points = stroke.points
        guard let first = points.first else { return [] }
        guard points.count > 1 else {
            return [Segment(start: first, control: nil, end: first, width: stroke.width(at: 0))]
        }
        func mid(_ i: Int) -> CGPoint {
            CGPoint(x: (points[i].x + points[i + 1].x) / 2, y: (points[i].y + points[i + 1].y) / 2)
        }
        let last = points.count - 1
        var pieces = [Segment(start: first, control: nil, end: mid(0), width: stroke.width(at: 0))]
        for i in 1..<last {
            pieces.append(Segment(start: mid(i - 1), control: points[i], end: mid(i), width: stroke.width(at: i)))
        }
        pieces.append(Segment(start: mid(last - 1), control: nil, end: points[last], width: stroke.width(at: last)))
        return pieces
    }

    /// Widths are drawn in quarter-point steps, one path per step, so a
    /// signature is a handful of draw calls rather than one per sample.
    static func widthBucket(_ width: CGFloat) -> Int {
        Int((width * 4).rounded())
    }

    // MARK: Feedback

    /// "Empty" or "Signed".
    static func accessibilityValue(_ signature: DSSignature) -> String {
        signature.isEmpty ? "Empty" : "Signed"
    }

    /// The tick when the pen touches down: only on an empty pad, where ink
    /// starting is the moment worth feeling.
    static func penDownHaptic(padIsEmpty: Bool) -> DSHapticStyle? {
        padIsEmpty ? .soft : nil
    }
}

/// The pen during one stroke: where it was, when, and how wide it was writing.
struct DSSignaturePen: Equatable {
    private(set) var last: CGPoint?
    private(set) var lastTime: TimeInterval = 0
    private(set) var width: CGFloat = DSSignatureLogic.startWidth

    /// Touch-down: a new stroke of one point at the resting width.
    mutating func down(at point: CGPoint, time: TimeInterval) -> DSSignatureStroke {
        last = point
        lastTime = time
        width = DSSignatureLogic.startWidth
        return DSSignatureStroke(points: [point], widths: [width])
    }

    /// The finger moved to `point` at `time`. Appends it to `stroke` with a
    /// width from the speed since the last sample, unless it is closer than
    /// `minDistance`. Returns whether the stroke changed.
    @discardableResult
    mutating func move(to point: CGPoint, time: TimeInterval, in stroke: inout DSSignatureStroke) -> Bool {
        guard let last, point.x.isFinite, point.y.isFinite else { return false }
        let distance = DSSignatureLogic.distance(last, point)
        guard distance >= DSSignatureLogic.minDistance else { return false }
        let interval = time.isFinite ? max(time - lastTime, DSSignatureLogic.minInterval) : DSSignatureLogic.minInterval
        width = DSSignatureLogic.nextWidth(previous: width, speed: Double(distance) / interval)
        stroke.append(point, width: width)
        self.last = point
        lastTime = time
        return true
    }

    mutating func lift() {
        last = nil
    }
}

// MARK: - Renderer

/// Draws strokes into a graphics context: shared by the pad and the export.
enum DSSignatureRenderer {
    static func draw(_ strokes: [DSSignatureStroke], in context: inout GraphicsContext, color: Color) {
        var lines: [Int: Path] = [:]
        var dots = Path()
        for stroke in strokes {
            for piece in DSSignatureLogic.segments(of: stroke) {
                if piece.start == piece.end {
                    let r = piece.width / 2
                    dots.addEllipse(in: CGRect(x: piece.start.x - r, y: piece.start.y - r, width: r * 2, height: r * 2))
                    continue
                }
                let bucket = DSSignatureLogic.widthBucket(piece.width)
                var path = lines[bucket] ?? Path()
                path.move(to: piece.start)
                if let control = piece.control {
                    path.addQuadCurve(to: piece.end, control: control)
                } else {
                    path.addLine(to: piece.end)
                }
                lines[bucket] = path
            }
        }
        let shading = GraphicsContext.Shading.color(color)
        for (bucket, path) in lines {
            let style = StrokeStyle(lineWidth: CGFloat(bucket) / 4, lineCap: .round, lineJoin: .round)
            context.stroke(path, with: shading, style: style)
        }
        context.fill(dots, with: shading)
    }
}

// MARK: - DSSignaturePad

/// A pad to sign with a finger, over a `DSSignature` you own.
///
///     @State private var signature = DSSignature()
///
///     DSSignaturePad(signature: $signature)
///         .frame(height: 200)
///
/// Ink thickens when the pen slows and thins when it speeds up. A Clear button
/// appears once there is ink. A stroke reaches the binding when the finger
/// lifts. The pad fills the width it is offered and is at least 160 pt tall.
public struct DSSignaturePad: View {

    // MARK: Configuration

    @Binding private var signature: DSSignature
    private let placeholder: String
    private let color: Color?
    private let accessibilityLabelText: String

    // MARK: State

    /// The stroke under the finger, drawn on top until it lifts.
    @State private var live: DSSignatureStroke?
    @State private var pen = DSSignaturePen()
    @State private var size: CGSize = .zero
    /// Ink that was just cleared, fading out.
    @State private var fading: [DSSignatureStroke] = []
    @State private var fadeOpacity: Double = 0
    /// Resets on end *and* on cancel, so a stolen touch still keeps its ink.
    @GestureState private var isDrawing = false

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @DSThemed private var theme

    // MARK: Init

    /// - Parameters:
    ///   - signature: The strokes. Starts empty with `DSSignature()`; clear it
    ///     from your own code with `signature.clear()`.
    ///   - placeholder: The prompt under the signing line while the pad is empty.
    ///   - color: The ink. Defaults to the theme's primary text colour.
    ///   - accessibilityLabel: What VoiceOver calls the pad.
    public init(
        signature: Binding<DSSignature>,
        placeholder: String = "Sign here",
        color: Color? = nil,
        accessibilityLabel: String = "Signature"
    ) {
        self._signature = signature
        self.placeholder = placeholder
        self.color = color
        self.accessibilityLabelText = accessibilityLabel
    }

    // MARK: Body

    public var body: some View {
        ZStack(alignment: .topTrailing) {
            pad
            if !signature.isEmpty && isEnabled {
                DSIconButton(
                    icon: "arrow.counterclockwise",
                    color: theme.palette.textSecondary,
                    accessibilityLabel: "Clear signature"
                ) {
                    signature.clear()
                }
                .padding(DSSpacing.xxs)
                .transition(.opacity.combined(with: .scale(scale: DSPress.scale)))
            }
        }
        .animation(reduceMotion ? nil : DSAnimation.springSnappy, value: signature.isEmpty)
        .opacity(isEnabled ? 1 : Metrics.disabledOpacity)
        .onChange(of: isDrawing) { _, drawing in
            // A touch taken away without `onEnded` (a sheet, the system).
            if !drawing { commit() }
        }
        .onChange(of: signature) { old, new in
            guard new.isEmpty, !old.isEmpty, !reduceMotion else { return }
            fading = old.strokes
            fadeOpacity = 1
            withAnimation(DSAnimation.fast) {
                fadeOpacity = 0
            } completion: {
                fading = []
            }
        }
    }

    private var pad: some View {
        let ink = color ?? theme.palette.textPrimary
        let shape = RoundedRectangle(cornerRadius: DSRadius.surface, style: .continuous)
        let committed = signature.strokes
        let current = live.map { [$0] } ?? []

        return ZStack {
            guide
            DSSignatureInk(strokes: committed + current, color: ink)
            if !fading.isEmpty {
                DSSignatureInk(strokes: fading, color: ink)
                    .opacity(fadeOpacity)
            }
        }
        .frame(maxWidth: .infinity, minHeight: Metrics.minHeight)
        .background(theme.subtleFill, in: shape)
        .clipShape(shape)
        .dsWashEdge(radius: DSRadius.surface)
        .contentShape(shape)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .gesture(drawGesture, including: isEnabled ? .all : .none)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabelText)
        .accessibilityValue(DSSignatureLogic.accessibilityValue(signature))
        .accessibilityHint("Double-tap, then sign with one finger.")
        .accessibilityActions {
            if !signature.isEmpty && isEnabled {
                Button("Clear") { signature.clear() }
            }
        }
        #if os(iOS)
        .accessibilityDirectTouch(true, options: .requiresActivation)
        #endif
    }

    /// The signing line with its "×", and the prompt while the pad is empty.
    private var guide: some View {
        let isBlank = signature.isEmpty && live == nil
        return VStack(alignment: .leading, spacing: DSSpacing.xs) {
            Spacer(minLength: 0)
            HStack(spacing: DSSpacing.xs) {
                Image(systemName: "xmark")
                    .dsFont(.footnote)
                    .foregroundStyle(theme.palette.textTertiary)
                Capsule(style: .continuous)
                    .fill(theme.palette.textTertiary.opacity(Metrics.guideOpacity))
                    .frame(height: Metrics.guideThickness)
            }
            Text(placeholder)
                .ds(.footnote, color: theme.palette.textTertiary)
                .opacity(isBlank ? 1 : 0)
                .animation(reduceMotion ? nil : DSAnimation.fast, value: isBlank)
        }
        .padding(DSSpacing.lg)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    // MARK: Gesture

    private var drawGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isDrawing) { _, state, _ in state = true }
            .onChanged { value in
                guard isEnabled, size.width > 0, size.height > 0 else { return }
                let time = value.time.timeIntervalSinceReferenceDate
                let point = DSSignatureLogic.clamped(value.location, to: size)
                if var stroke = live {
                    if pen.move(to: point, time: time, in: &stroke) { live = stroke }
                } else {
                    if let haptic = DSSignatureLogic.penDownHaptic(padIsEmpty: signature.isEmpty) {
                        DSHapticEngine.shared.fire(haptic)
                    }
                    var stroke = pen.down(at: DSSignatureLogic.clamped(value.startLocation, to: size), time: time)
                    pen.move(to: point, time: time, in: &stroke)
                    live = stroke
                }
            }
            .onEnded { _ in commit() }
    }

    /// The finger lifted: the stroke joins the signature.
    private func commit() {
        guard let stroke = live else { return }
        live = nil
        pen.lift()
        signature.strokes.append(stroke)
    }
}

// MARK: - Ink

/// The strokes, drawn in a `Canvas`.
private struct DSSignatureInk: View {
    let strokes: [DSSignatureStroke]
    let color: Color

    var body: some View {
        Canvas { context, _ in
            DSSignatureRenderer.draw(strokes, in: &context, color: color)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

// MARK: - Preview

#if DEBUG
private struct DSSignaturePadPreviewHost: View {
    @State private var theme = DSTheme()
    @State private var signature = DSSignature()
    @State private var locked = DSSignature()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.xl) {
                DSPreviewThemeDots(theme: theme)

                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.md) {
                        Text("Sign to accept delivery").ds(.title3)
                        DSSignaturePad(signature: $signature)
                        HStack {
                            Text("\(Int(signature.inkLength)) pt of ink")
                                .ds(.footnote, color: DSColors.textSecondary)
                            Spacer()
                            DSButton("Undo", variant: .ghost, size: .small) { signature.undo() }
                                .disabled(signature.isEmpty)
                        }
                    }
                }

                DSCard {
                    DSSignaturePad(signature: $locked, placeholder: "Signing is closed",
                                   color: DSColors.secondary)
                        .disabled(true)
                }
            }
            .dsScreenPadding()
            .padding(.vertical, DSSpacing.xl)
        }
        .dsBackdrop()
        .dsTheme(theme)
    }
}

#Preview("Signature Pad — Light") {
    DSSignaturePadPreviewHost().preferredColorScheme(.light)
}

#Preview("Signature Pad — Dark") {
    DSSignaturePadPreviewHost().preferredColorScheme(.dark)
}
#endif
