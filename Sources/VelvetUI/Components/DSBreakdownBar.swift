import SwiftUI

// MARK: - Design System Breakdown Bar
// One bar split into parts: what fills a phone's storage, where a month's budget
// went, the macros of a meal, the answers to a poll, the hours of a week. It is
// the "what is this made of?" view, which a bar chart of separate values can't
// answer at a glance.
//
// Parts sit side by side from the leading edge, each as wide as its share, with
// a small gap between them (no borders). Pass a `total` larger than the sum (a
// 256 GB disk, a $2,000 budget) and the rest of the bar is a flat wash: what's
// left. A legend under the bar names every part with its percentage; the
// percentages are rounded so they always add up to 100.
//
// Pass a `selection` binding to make it interactive: a tap on a part (or its
// legend entry) lifts it, the bar grows around it and the other parts dim, on
// `DSAnimation.springSnappy` with a `.selection` tick. Tapping it again, or the
// empty rest of the bar, clears the selection. The component draws no amount of
// its own: show the selected part's numbers yourself, as with `DSHeatmap`.
//
// The rules (cleaning the values, shares, percentages that add up to 100, the
// widths with a minimum for tiny parts, mapping a touch to a part, the default
// accent ramp, VoiceOver stepping and the spoken text) live in
// `DSBreakdownBarLogic`, a pure type the tests pin.
//
// Feel: on appear the parts grow in from the leading edge one after another.
// Under Reduce Motion they are simply there, and the selection fades instead of
// springing.

/// One part of a `DSBreakdownBar`: a name, an amount and an optional color.
public struct DSBreakdownSegment: Identifiable, Hashable, Sendable {
    /// The name, which is also the part's identity for the selection.
    public var label: String
    /// The amount, in any unit, as long as every part uses the same one.
    public var value: Double
    /// The part's fill. `nil` takes a step of the theme accent.
    public var color: Color?

    public var id: String { label }

    /// - Parameters:
    ///   - label: The part's name ("Photos"). Keep names unique within one bar.
    ///   - value: Its amount. Negative and non-finite amounts count as zero.
    ///   - color: Its fill. `nil` (default) takes a step of the theme accent, deepest first.
    public init(_ label: String, value: Double, color: Color? = nil) {
        self.label = label
        self.value = value
        self.color = color
    }
}

/// The breakdown bar's rules, kept out of the view so they can be tested.
enum DSBreakdownBarLogic {
    /// The faintest step of the default accent ramp.
    static let minimumOpacity: Double = 0.3
    /// Delay between one part's entrance and the next.
    static let revealStep: Double = 0.06
    /// The whole entrance starts within this long, however many parts there are.
    static let maxRevealDelay: Double = 0.36

    /// A usable amount: negative, NaN and infinite amounts count as zero.
    static func clean(_ value: Double) -> Double {
        value.isFinite && value > 0 ? value : 0
    }

    /// Each part's share of the bar, and the share left over, all in `0...1`.
    /// The bar spans `total` when it's larger than the sum of the parts,
    /// otherwise the sum. With nothing to show, every share is zero.
    static func shares(_ values: [Double], total: Double?) -> (parts: [Double], rest: Double) {
        let cleaned = values.map(clean)
        let sum = cleaned.reduce(0, +)
        let span = max(clean(total ?? 0), sum)
        guard span > 0 else { return (cleaned.map { _ in 0 }, 0) }
        return (cleaned.map { $0 / span }, max(span - sum, 0) / span)
    }

    /// Whole percentages for `shares` that add up to exactly 100 (largest
    /// remainder: round everything down, then give the missing points to the
    /// shares that lost the most). All zero when every share is zero.
    static func percentages(_ shares: [Double]) -> [Int] {
        let cleaned = shares.map(clean)
        let sum = cleaned.reduce(0, +)
        guard sum > 0 else { return cleaned.map { _ in 0 } }
        let exact = cleaned.map { $0 / sum * 100 }
        var result = exact.map { Int($0.rounded(.down)) }
        let missing = 100 - result.reduce(0, +)
        let byRemainder = exact.indices.sorted { lhs, rhs in
            let left = exact[lhs] - Double(result[lhs])
            let right = exact[rhs] - Double(result[rhs])
            return left != right ? left > right : lhs < rhs
        }
        for index in byRemainder.prefix(max(missing, 0)) {
            result[index] += 1
        }
        return result
    }

    /// A percentage as the legend shows it: "41%", or "<1%" for a part too
    /// small to round up to one but still there.
    static func percentText(_ percent: Int, share: Double) -> String {
        percent == 0 && clean(share) > 0 ? "<1%" : "\(percent)%"
    }

    /// The width of each piece in a bar `width` wide, with `spacing` between the
    /// pieces that show. A piece with no share is zero wide and takes no gap.
    /// Every other piece is at least `minimum` wide (less only when the bar is
    /// too narrow for that); the rest of the room is shared out by share.
    static func widths(_ shares: [Double], in width: CGFloat, spacing: CGFloat, minimum: CGFloat) -> [CGFloat] {
        let cleaned = shares.map(clean)
        let visible = cleaned.indices.filter { cleaned[$0] > 0 }
        var widths = cleaned.map { _ in CGFloat(0) }
        guard !visible.isEmpty, width.isFinite, width > 0 else { return widths }
        let room = width - max(spacing, 0) * CGFloat(visible.count - 1)
        guard room > 0 else { return widths }
        let floor = min(max(minimum, 0), room / CGFloat(visible.count))

        // Pin the pieces that would come out under the floor, then share the
        // rest of the room among the others; repeat until nobody is under it.
        var pinned = Set<Int>()
        while true {
            let free = visible.filter { !pinned.contains($0) }
            let freeRoom = room - floor * CGFloat(pinned.count)
            let freeShare = free.reduce(0) { $0 + cleaned[$1] }
            let under = free.filter { freeShare > 0 && CGFloat(cleaned[$0] / freeShare) * freeRoom < floor }
            if under.isEmpty || under.count == free.count {
                for index in visible {
                    if pinned.contains(index) || under.contains(index) || freeShare <= 0 {
                        widths[index] = floor
                    } else {
                        widths[index] = CGFloat(cleaned[index] / freeShare) * freeRoom
                    }
                }
                return widths
            }
            pinned.formUnion(under)
        }
    }

    /// The piece under `x`, given the `widths` laid out from 0 with `spacing`
    /// between visible pieces. A point in a gap belongs to the piece before it;
    /// a point outside the bar is `nil`.
    static func piece(atX x: CGFloat, widths: [CGFloat], spacing: CGFloat) -> Int? {
        guard x.isFinite, x >= 0 else { return nil }
        let visible = widths.indices.filter { widths[$0] > 0 }
        var start: CGFloat = 0
        for (position, index) in visible.enumerated() {
            let end = start + widths[index]
            let isLast = position == visible.count - 1
            if isLast ? x <= end : x < end + spacing { return index }
            start = end + spacing
        }
        return nil
    }

    /// The default fill strength of part `index` of `count`: the first is the
    /// full accent, the last `minimumOpacity`, evenly in between.
    static func opacity(at index: Int, count: Int) -> Double {
        guard count > 1 else { return 1 }
        let position = Double(min(max(index, 0), count - 1)) / Double(count - 1)
        return 1 - position * (1 - minimumOpacity)
    }

    /// The part `offset` steps from `current` among the parts that show
    /// (`visible`, in order), or `nil` past either end. With nothing selected,
    /// any step lands on the first part.
    static func step(from current: Int?, by offset: Int, in visible: [Int]) -> Int? {
        guard let first = visible.first else { return nil }
        guard let current, let position = visible.firstIndex(of: current) else { return first }
        let target = position + offset
        return visible.indices.contains(target) ? visible[target] : nil
    }

    /// What VoiceOver reads for a selected part: "Photos, 41%".
    static func accessibilityValue(label: String, percent: Int, share: Double) -> String {
        "\(label), \(percentText(percent, share: share))"
    }

    /// What VoiceOver reads with nothing selected: every part that shows, then
    /// the rest. "Photos 41%, Apps 22%, 37% free". "No data" when empty.
    static func summary(labels: [String], percentages: [Int], shares: [Double], rest: (percent: Int, share: Double)?, restLabel: String) -> String {
        var parts: [String] = []
        for index in labels.indices where index < shares.count && index < percentages.count && clean(shares[index]) > 0 {
            parts.append("\(labels[index]) \(percentText(percentages[index], share: shares[index]))")
        }
        if let rest, clean(rest.share) > 0 {
            parts.append("\(percentText(rest.percent, share: rest.share)) \(restLabel)")
        }
        return parts.isEmpty ? "No data" : parts.joined(separator: ", ")
    }

    /// When part `index` starts growing in.
    static func revealDelay(index: Int) -> Double {
        min(Double(max(index, 0)) * revealStep, maxRevealDelay)
    }
}

private enum Metrics {
    /// Height of the bar at rest: DSSpacing.sm (12).
    static let barHeight: CGFloat = DSSpacing.sm
    /// Height of a lifted part: DSSpacing.lg (20). The bar reserves it.
    static let liftedHeight: CGFloat = DSSpacing.lg
    /// Gap between parts: DSSpacing.xxxs (2).
    static let spacing: CGFloat = DSSpacing.xxxs
    /// The narrowest a part with any share is drawn: DSSpacing.xxs (4).
    static let minimumWidth: CGFloat = DSSpacing.xxs
    /// Corner radius of each part: DSRadius.xs (4).
    static let radius: CGFloat = DSRadius.xs
    /// Size of a legend dot: DSSpacing.xs (8).
    static let dot: CGFloat = DSSpacing.xs
    /// Opacity of the other parts while one is selected.
    static let dimmedOpacity: Double = 0.4
    /// A part's width before its entrance (not zero: a singular transform warns).
    static let hiddenScale: CGFloat = 0.01
    /// Opacity of a disabled bar, the same as `DSToggle`.
    static let disabledOpacity: Double = 0.5
}

/// One bar split into parts by share (storage, a budget, macros, a poll), with a
/// legend that names each part and its percentage.
///
/// Pass `total` to leave the rest of the bar as free space. Pass `selection`
/// to let a tap pick a part; without it the bar is a static chart.
public struct DSBreakdownBar: View {
    private let segments: [DSBreakdownSegment]
    private let total: Double?
    private let selection: Binding<String?>?
    private let restLabel: String
    private let showsLegend: Bool
    private let label: String

    @State private var barWidth: CGFloat = 0
    @State private var revealed = false
    @DSThemed private var theme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// - Parameters:
    ///   - segments: The parts, in the order they're drawn from the leading edge.
    ///   - total: What the whole bar stands for (a disk's capacity, a budget). When it's larger than the sum of the parts, the rest of the bar is free space. `nil` (default) makes the parts fill the bar.
    ///   - selection: The selected part's label, or `nil`. Omit for a static bar.
    ///   - restLabel: What the free space is called in the legend and to VoiceOver. Defaults to "free".
    ///   - showsLegend: Whether to draw the legend under the bar. Defaults to `true`.
    ///   - accessibilityLabel: What VoiceOver reads for the bar. Defaults to "Breakdown".
    public init(
        _ segments: [DSBreakdownSegment],
        total: Double? = nil,
        selection: Binding<String?>? = nil,
        restLabel: String = "free",
        showsLegend: Bool = true,
        accessibilityLabel: String = "Breakdown"
    ) {
        self.segments = segments
        self.total = total
        self.selection = selection
        self.restLabel = restLabel
        self.showsLegend = showsLegend
        self.label = accessibilityLabel
    }

    public var body: some View {
        let shares = DSBreakdownBarLogic.shares(segments.map(\.value), total: total)
        let pieces = shares.parts + [shares.rest]
        let percentages = DSBreakdownBarLogic.percentages(pieces)
        let widths = DSBreakdownBarLogic.widths(pieces, in: barWidth, spacing: Metrics.spacing, minimum: Metrics.minimumWidth)
        let selected = selectedIndex

        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            bar(widths: widths, selected: selected)
            if showsLegend {
                legend(shares: shares, percentages: percentages, selected: selected)
            }
        }
        .opacity(isEnabled ? 1 : Metrics.disabledOpacity)
        .task(id: barWidth > 0) {
            // The parts only exist once the bar is measured, so the entrance
            // waits for that render, then each part animates `revealed` with its
            // own delayed spring (or none under Reduce Motion).
            if barWidth > 0 { revealed = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(accessibilityValue(shares: shares, percentages: percentages, selected: selected))
        .modifier(DSBreakdownBarAdjustable(isEnabled: selection != nil) { offset in
            step(by: offset, shares: shares.parts)
        })
    }

    private var selectionAnimation: Animation {
        reduceMotion ? DSAnimation.fast : DSAnimation.springSnappy
    }

    /// The index of the selected part, if its label is in the bar.
    private var selectedIndex: Int? {
        guard let name = selection?.wrappedValue else { return nil }
        return segments.firstIndex { $0.label == name }
    }

    // MARK: Bar

    /// The row is a greedy `Color.clear` that takes the offered width; the parts
    /// are drawn in its overlay, so their widths (computed from that measured
    /// width) can never feed back into it. A part sized from the width inside
    /// the measured stack would overflow it by a gap and grow it every pass.
    private func bar(widths: [CGFloat], selected: Int?) -> some View {
        Color.clear
            .frame(maxWidth: .infinity, minHeight: Metrics.liftedHeight, maxHeight: Metrics.liftedHeight)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                barWidth = width
            }
            .overlay(alignment: .leading) {
                HStack(spacing: Metrics.spacing) {
                    ForEach(widths.indices.filter { widths[$0] > 0 }, id: \.self) { index in
                        piece(index, width: widths[index], selected: selected)
                    }
                }
            }
            .contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .local) { location in
            tap(atX: location.x, widths: widths)
        }
    }

    @ViewBuilder
    private func piece(_ index: Int, width: CGFloat, selected: Int?) -> some View {
        let isRest = index >= segments.count
        let isSelected = index == selected
        let isDimmed = selected != nil && !isSelected && !isRest
        RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous)
            .fill(isRest ? restFill : fill(for: index))
            .frame(width: width, height: isSelected ? Metrics.liftedHeight : Metrics.barHeight)
            .dsShadow(isSelected ? .sm : .none)
            .opacity(isDimmed ? Metrics.dimmedOpacity : 1)
            .scaleEffect(x: revealed || isRest ? 1 : Metrics.hiddenScale, y: 1, anchor: .leading)
            .zIndex(isSelected ? 1 : 0)
            .animation(selectionAnimation, value: isSelected)
            .animation(selectionAnimation, value: isDimmed)
            .animation(
                reduceMotion ? nil : DSAnimation.springSmooth.delay(DSBreakdownBarLogic.revealDelay(index: index)),
                value: revealed
            )
    }

    private func fill(for index: Int) -> Color {
        if segments.indices.contains(index), let color = segments[index].color { return color }
        return theme.accent.opacity(DSBreakdownBarLogic.opacity(at: index, count: segments.count))
    }

    /// The free space: a flat wash on a backdrop; off one the wash is near-white,
    /// so use the palette's neutral line color (as DSSkeleton and DSHeatmap do).
    private var restFill: Color {
        theme.onBackdrop ? theme.washSurface : theme.palette.border
    }

    // MARK: Legend

    private func legend(shares: (parts: [Double], rest: Double), percentages: [Int], selected: Int?) -> some View {
        DSFlowLayout(spacing: DSSpacing.md, lineSpacing: DSSpacing.xs) {
            ForEach(segments.indices, id: \.self) { index in
                legendEntry(index, share: shares.parts[index], percent: percentages[index], selected: selected)
            }
            if shares.rest > 0 {
                legendItem(
                    name: restLabel,
                    percent: DSBreakdownBarLogic.percentText(percentages[segments.count], share: shares.rest),
                    color: restFill,
                    isDimmed: selected != nil
                )
            }
        }
    }

    private func legendEntry(_ index: Int, share: Double, percent: Int, selected: Int?) -> some View {
        legendItem(
            name: segments[index].label,
            percent: DSBreakdownBarLogic.percentText(percent, share: share),
            color: fill(for: index),
            isDimmed: selected != nil && selected != index
        )
        .onTapGesture {
            if share > 0 { toggle(index) }
        }
    }

    private func legendItem(name: String, percent: String, color: Color, isDimmed: Bool) -> some View {
        HStack(spacing: DSSpacing.xxs) {
            Circle()
                .fill(color)
                .frame(width: Metrics.dot, height: Metrics.dot)
            Text(name)
                .ds(.footnote, color: theme.palette.textPrimary)
            Text(percent)
                .ds(.footnote, color: theme.palette.textSecondary)
                .monospacedDigit()
        }
        .opacity(isDimmed ? Metrics.dimmedOpacity : 1)
        .animation(selectionAnimation, value: isDimmed)
        .contentShape(Rectangle())
    }

    // MARK: Behavior

    private func tap(atX x: CGFloat, widths: [CGFloat]) {
        guard isEnabled, selection != nil,
              let index = DSBreakdownBarLogic.piece(atX: x, widths: widths, spacing: Metrics.spacing) else { return }
        guard segments.indices.contains(index) else {
            // The free space: a tap there clears the selection.
            if selectedIndex != nil { select(nil) }
            return
        }
        toggle(index)
    }

    private func toggle(_ index: Int) {
        guard isEnabled, selection != nil, segments.indices.contains(index) else { return }
        select(selectedIndex == index ? nil : index)
    }

    private func step(by offset: Int, shares: [Double]) {
        let visible = shares.indices.filter { shares[$0] > 0 }
        guard isEnabled,
              let index = DSBreakdownBarLogic.step(from: selectedIndex, by: offset, in: visible),
              index != selectedIndex else { return }
        select(index)
    }

    private func select(_ index: Int?) {
        guard let selection else { return }
        DSHapticEngine.shared.fire(.selection)
        withAnimation(selectionAnimation) {
            selection.wrappedValue = index.map { segments[$0].label }
        }
    }

    private func accessibilityValue(shares: (parts: [Double], rest: Double), percentages: [Int], selected: Int?) -> String {
        if let selected, shares.parts.indices.contains(selected), shares.parts[selected] > 0 {
            return DSBreakdownBarLogic.accessibilityValue(
                label: segments[selected].label,
                percent: percentages[selected],
                share: shares.parts[selected]
            )
        }
        return DSBreakdownBarLogic.summary(
            labels: segments.map(\.label),
            percentages: percentages,
            shares: shares.parts,
            rest: (percentages[segments.count], shares.rest),
            restLabel: restLabel
        )
    }
}

// MARK: - Accessibility

/// Swipe up or down for the next or previous part, only when the bar is
/// interactive (a static chart isn't adjustable).
private struct DSBreakdownBarAdjustable: ViewModifier {
    let isEnabled: Bool
    let step: (Int) -> Void

    func body(content: Content) -> some View {
        if isEnabled {
            content.accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: step(1)
                case .decrement: step(-1)
                @unknown default: break
                }
            }
        } else {
            content
        }
    }
}

// MARK: - Preview

#if DEBUG
private struct DSBreakdownBarPreviewHost: View {
    @State private var theme = DSTheme()
    @State private var selected: String?

    private static let storage: [DSBreakdownSegment] = [
        DSBreakdownSegment("Photos", value: 61.4),
        DSBreakdownSegment("Apps", value: 38.2),
        DSBreakdownSegment("Messages", value: 12.9),
        DSBreakdownSegment("System", value: 9.6),
        DSBreakdownSegment("Other", value: 0.4),
    ]

    private static let macros: [DSBreakdownSegment] = [
        DSBreakdownSegment("Carbs", value: 52, color: DSColors.warning),
        DSBreakdownSegment("Protein", value: 31, color: DSColors.success),
        DSBreakdownSegment("Fat", value: 17, color: DSColors.info),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.xl) {
                DSPreviewThemeDots(theme: theme)

                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.sm) {
                        Text("iPhone storage").ds(.title3)
                        DSBreakdownBar(Self.storage, total: 128, selection: $selected, accessibilityLabel: "Storage")
                        Text(selected ?? "Tap a part")
                            .ds(.footnote, color: DSColors.textSecondary)
                    }
                }

                VStack(alignment: .leading, spacing: DSSpacing.sm) {
                    Text("Static, custom colors").ds(.overline, color: DSColors.textSecondary)
                    DSBreakdownBar(Self.macros, accessibilityLabel: "Macros")
                }

                VStack(alignment: .leading, spacing: DSSpacing.sm) {
                    Text("Disabled").ds(.overline, color: DSColors.textSecondary)
                    DSBreakdownBar(Self.storage, total: 128, selection: $selected)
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

#Preview("Breakdown Bar — Light") {
    DSBreakdownBarPreviewHost().preferredColorScheme(.light)
}

#Preview("Breakdown Bar — Dark") {
    DSBreakdownBarPreviewHost().preferredColorScheme(.dark)
}
#endif
