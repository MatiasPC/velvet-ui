# DSCompareSlider

Two versions of the same thing, one over the other, split by a handle you drag: before and after a photo filter or an edit, a room before and after a renovation, progress photos, an old map and a new one, a design and its build. Comparing a detail at the same spot is the point of a before/after, which flipping or swapping whole views can't do.

**Platforms:** iOS 18+ · macOS 15+  ·  **Source:** [`DSCompareSlider.swift`](../../Sources/VelvetUI/Components/DSCompareSlider.swift)

## Install

```swift
// Package.swift
.package(url: "https://github.com/MatiasPC/velvet-ui.git", from: "0.2.0")
// target dependencies
.product(name: "VelvetUI", package: "velvet-ui")
```

In Xcode: File → Add Package Dependencies… → paste `https://github.com/MatiasPC/velvet-ui.git`. Inject the theme once at your app root (`@State private var theme = DSTheme(style: .sunset)` + `.dsTheme(theme)`); see [the README](../../README.md#install) for the full setup. Copying sources instead? `velvet.swift add DSCompareSlider` copies it with the shared core.

## Usage

```swift
import VelvetUI

struct RenovationCard: View {
    @State private var split = 0.5

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                Text("Kitchen").ds(.title3)
                DSCompareSlider(position: $split, accessibilityLabel: "Kitchen, before and after") {
                    Image("kitchen-before").resizable().scaledToFill()
                } after: {
                    Image("kitchen-after").resizable().scaledToFill()
                }
                .aspectRatio(4 / 3, contentMode: .fit)
            }
        }
    }
}
```

`before` shows left of the handle and `after` right of it; `position` is how much of `before` shows, from the left edge. Both views are laid out at the slider's full size and only the cut moves, so they line up as long as they frame the same thing. The slider fills the space it's offered: give it a height or an aspect ratio. It clips to `DSRadius.surface` corners, so a `scaledToFill` image never spills out.

## Parameters

| Parameter | Type | Default | Description |
|---|---|---|---|
| `position` | `Binding<Double>` | required | How much of `before` shows, `0...1`, from the left edge. Out-of-range values are drawn clamped; NaN is an even split. |
| `beforeLabel` | `String?` | `"Before"` | The glass label over the left side. `nil` hides it; VoiceOver still says "Before". |
| `afterLabel` | `String?` | `"After"` | The glass label over the right side. `nil` hides it; VoiceOver still says "After". |
| `accessibilityLabel` | `String` | `"Comparison"` | What VoiceOver calls the slider ("Kitchen, before and after"). |
| `before` | `@ViewBuilder () -> Before` | required | The earlier version, shown left of the handle. |
| `after` | `@ViewBuilder () -> After` | required | The later version, shown right of the handle. |

## Variants

```swift
struct FilterPreview: View {
    let photo: Image
    @State private var split = 0.5

    var body: some View {
        VStack(spacing: DSSpacing.lg) {
            // Your own names for the two sides.
            DSCompareSlider(position: $split, beforeLabel: "Original", afterLabel: "Vivid",
                            accessibilityLabel: "Filter") {
                photo.resizable().scaledToFill().grayscale(1)
            } after: {
                photo.resizable().scaledToFill()
            }
            .aspectRatio(3 / 2, contentMode: .fit)
            // No labels: VoiceOver still says "Before" and "After".
            DSCompareSlider(position: $split, beforeLabel: nil, afterLabel: nil) {
                photo.resizable().scaledToFill().blur(radius: DSSpacing.xs)
            } after: {
                photo.resizable().scaledToFill()
            }
            .aspectRatio(3 / 2, contentMode: .fit)
            // Dimmed and inert.
            DSCompareSlider(position: $split) {
                photo.resizable().scaledToFill().grayscale(1)
            } after: {
                photo.resizable().scaledToFill()
            }
            .aspectRatio(3 / 2, contentMode: .fit)
            .disabled(true)
        }
    }
}
```

## Behavior

- The handle is a 2 pt light line the full height with a 40 pt round knob in the middle, both on a soft shadow so they read on any photo. The knob's arrows are in the theme accent.
- Tap anywhere and the handle springs there (`springSnappy`). Drag sideways and it follows the finger (`DSAnimation.interactive`); past either edge it holds at the end. While the finger owns it, the knob lifts a little.
- A drag is judged once, after it has moved 8 pt: mostly sideways drives the handle, mostly vertical is left to the scroll view around it. So the slider sits in a scrolling screen without trapping the scroll.
- The side labels sit in the top corners on thin glass. Each fades out as its side narrows from 24% to 12% of the width, so a label never hangs over the other side.
- Haptics: a `.selection` tick when the finger catches the handle, another when it reaches or crosses the middle (an even split), and a firm `.rigid` detent on arriving at either end. A tap ticks once. Nothing in between, so dragging never buzzes.
- The split always runs left to right, like a timeline; your `before` and `after` content keeps its own layout direction.
- Reduce Motion: the handle moves without springs and the knob doesn't lift.
- Disabled (`.disabled(true)`): the handle dims to 50% and the slider ignores touches and VoiceOver adjustments.
- Reduce Transparency: the side labels fall back to a solid chip, like every `dsSurface`.

## Accessibility

- One adjustable element named by `accessibilityLabel`. Its value names both sides and how much of each shows: "Before 60 percent, After 40 percent", with your labels when you pass them. The two always add up to 100.
- A swipe up or down moves onto the next tenth (0.47 goes to 0.5 or 0.4), with a selection tick.
- The content views are hidden from VoiceOver inside the slider: describe what is being compared in `accessibilityLabel`.
- Dynamic Type: the side labels use `.ds(.caption1)` and scale.

## See also

- [DSFlipCard](DSFlipCard.md), two faces shown one at a time
- [DSSlider](DSSlider.md)
- [All components](../../README.md#components) · [Theming](../../README.md#theming)
