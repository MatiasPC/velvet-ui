# DSBreakdownBar

One bar split into parts by share: what fills a phone's storage, where a month's budget went, the macros of a meal, the answers to a poll, the hours of a week. A legend under the bar names every part with its percentage. Pass a `total` to leave the rest of the bar as free space, and a `selection` binding to let a tap lift a part.

**Platforms:** iOS 18+ · macOS 15+  ·  **Source:** [`DSBreakdownBar.swift`](../../Sources/VelvetUI/Components/DSBreakdownBar.swift)

## Install

```swift
// Package.swift
.package(url: "https://github.com/MatiasPC/velvet-ui.git", from: "0.2.0")
// target dependencies
.product(name: "VelvetUI", package: "velvet-ui")
```

In Xcode: File → Add Package Dependencies… → paste `https://github.com/MatiasPC/velvet-ui.git`. Inject the theme once at your app root (`@State private var theme = DSTheme(style: .sunset)` + `.dsTheme(theme)`); see [the README](../../README.md#install) for the full setup. Copying the source instead? `swift velvet.swift add DSBreakdownBar` also copies `DSFlowLayout`, which lays out the legend.

## Usage

```swift
import VelvetUI

struct StorageDemo: View {
    @State private var part: String?

    private let usage = [
        DSBreakdownSegment("Photos", value: 61.4),
        DSBreakdownSegment("Apps", value: 38.2),
        DSBreakdownSegment("Messages", value: 12.9),
        DSBreakdownSegment("System", value: 9.6),
    ]

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                Text("iPhone storage").ds(.title3)
                DSBreakdownBar(usage, total: 128, selection: $part, accessibilityLabel: "Storage")
                if let part, let gigabytes = usage.first(where: { $0.label == part })?.value {
                    Text("\(part): \(gigabytes.formatted()) GB").ds(.footnote)
                }
            }
        }
    }
}
```

The bar shows shares, not amounts. Show the selected part's amount yourself, as here, in your own unit. The binding holds the selected part's **label**, so keep labels unique within one bar.

## Parameters

| Parameter | Type | Default | Description |
|---|---|---|---|
| `segments` | `[DSBreakdownSegment]` | required | The parts, drawn in order from the leading edge. Negative and non-finite amounts count as zero. |
| `total` | `Double?` | `nil` | What the whole bar stands for: a disk's capacity, a budget. When it's larger than the sum of the parts, the rest is free space. `nil`, or a total smaller than the sum (over budget), makes the parts fill the bar. |
| `selection` | `Binding<String?>?` | `nil` | The selected part's label, or `nil`. Omit it for a static bar: no taps, not adjustable. |
| `restLabel` | `String` | `"free"` | What the free space is called in the legend and to VoiceOver ("left" for a budget). |
| `showsLegend` | `Bool` | `true` | Whether to draw the legend under the bar. |
| `accessibilityLabel` | `String` | `"Breakdown"` | What VoiceOver reads for the bar. Name what it breaks down: "Storage", "October budget". |

`DSBreakdownSegment(_ label: String, value: Double, color: Color? = nil)`: a part's name, its amount in any unit (the same for every part) and an optional fill.

## Variants

Your own colors, when the parts have meanings of their own:

```swift
struct MacrosDemo: View {
    @DSThemed private var theme

    var body: some View {
        DSBreakdownBar([
            DSBreakdownSegment("Carbs", value: 52, color: theme.palette.warning),
            DSBreakdownSegment("Protein", value: 31, color: theme.palette.success),
            DSBreakdownSegment("Fat", value: 17, color: theme.palette.info),
        ], accessibilityLabel: "Macros")
    }
}
```

A budget with what's left of it:

```swift
struct BudgetDemo: View {
    let spending: [DSBreakdownSegment]

    var body: some View {
        DSBreakdownBar(spending, total: 2000, restLabel: "left", accessibilityLabel: "October budget")
    }
}
```

## Behavior

- **Shares.** Each part is as wide as its share of the bar, after the small gaps between parts. The bar spans `total` when that's larger than the sum of the parts, otherwise the sum. A part with no amount takes no room and no gap.
- **Slivers stay visible.** A part with any amount is at least 4 pt wide; the larger parts give up the difference.
- **Colors.** Parts without a color take steps of the theme accent, from the full accent for the first down to 30% for the last, so put the biggest or most important part first. Past four or five parts, or when the parts mean something (macros, categories), pass colors. The free space is a flat wash (`theme.washSurface` on a backdrop, the palette's neutral line color off one).
- **Percentages** in the legend are whole numbers that always add up to 100 (largest remainder rounding), counting the free space. A part too small to round up to 1% reads "<1%".
- **Selection.** A tap on a part, or on its legend entry, lifts it: it grows from 12 to 20 pt tall with a small shadow and the other parts dim, on `DSAnimation.springSnappy`, with a `.selection` tick. Tapping it again, or the free space, clears the selection.
- **Entrance.** On appear the parts grow in from the leading edge one after another (`springSmooth`, 0.06 s apart; the last starts within 0.36 s).
- **Reduce Motion:** no entrance (the parts are simply there), and the selection fades instead of springing.
- **Disabled** (`.disabled(true)`): dimmed to 50%; taps and VoiceOver adjustments do nothing.
- No borders and no surface of its own: put it on a `DSCard` or the backdrop. It fills the width it's offered.

## Accessibility

- VoiceOver reads the bar and legend as one element: the `accessibilityLabel`, then every part with its share and the free space ("Photos 48%, Apps 30%, Messages 10%, System 7%, 5% free") or, with a part selected, that part ("Apps, 30%").
- With a `selection` binding it's adjustable: swipe up or down for the next or previous part (the first swipe starts on the first part), stopping at the ends.
- Legend text uses `.ds(.footnote)`, so it scales with Dynamic Type and wraps onto more lines when it needs to.

## See also

- [Charts](Charts.md): `DSBarChart` to compare separate values side by side, `DSSparkline` for a trend.
- [Progress](Progress.md): `DSLinearProgress` for one value toward a goal.
- [DSHeatmap](DSHeatmap.md): amounts over days.
- [All components](../../README.md#components) · [Theming](../../README.md#theming)
