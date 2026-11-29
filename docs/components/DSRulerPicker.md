# DSRulerPicker

A value picked on a ruler: body weight and height in onboarding, a tip percentage, a temperature, a zoom level. A tape of ticks slides under a fixed accent needle, so a long range with fine steps (30–200 kg in tenths) stays easy to set precisely, which a slider the width of the screen can't do.

**Platforms:** iOS 18+ · macOS 15+  ·  **Source:** [`DSRulerPicker.swift`](../../Sources/VelvetUI/Components/DSRulerPicker.swift)

## Install

```swift
// Package.swift
.package(url: "https://github.com/MatiasPC/velvet-ui.git", from: "0.2.0")
// target dependencies
.product(name: "VelvetUI", package: "velvet-ui")
```

In Xcode: File → Add Package Dependencies… → paste `https://github.com/MatiasPC/velvet-ui.git`. Inject the theme once at your app root (`@State private var theme = DSTheme(style: .sunset)` + `.dsTheme(theme)`); see [the README](../../README.md#install) for the full setup. Copying sources instead? `DSRulerPicker` shares its value mapping with [DSSlider](DSSlider.md), so `velvet.swift add DSRulerPicker` copies both.

## Usage

```swift
import VelvetUI

struct WeightDemo: View {
    @State private var weight: Double = 68.4

    var body: some View {
        DSScreen(backdrop: true) {
            DSCard {
                VStack(spacing: DSSpacing.md) {
                    Text(weight.formatted(.number.precision(.fractionLength(1))) + " kg")
                        .ds(.displayMedium)
                    DSRulerPicker(value: $weight, in: 30...200, step: 0.1,
                                  accessibilityLabel: "Weight, kilograms")
                }
            }
            .dsScreenPadding()
        }
    }
}
```

The ruler draws no read-out of the value: show it above, in your own units and format. It fills the width it is offered and is a fixed 68 pt tall.

## Parameters

| Parameter | Type | Default | Description |
|---|---|---|---|
| `value` | `Binding<Double>` | required | The value. It is kept inside `in` and on a notch: an out-of-range or off-notch value is snapped and written back. |
| `bounds` | `ClosedRange<Double>` | required | Allowed values. Declared as `in bounds:` at the call site. Both ends must be finite. |
| `step` | `Double` | `1` | Distance between two notches, counted from the lower bound. Zero, negative or non-finite means `1`. The upper bound is always reachable, as in [DSSlider](DSSlider.md). |
| `accent` | `Color?` | `nil` | Colour of the needle. Defaults to the theme accent. |
| `accessibilityLabel` | `String` | `"Ruler"` | What VoiceOver calls the ruler ("Weight, kilograms"). |

## Variants

```swift
struct RulerPickerVariantsDemo: View {
    @State private var height: Double = 172
    @State private var tip: Double = 18

    var body: some View {
        VStack(spacing: DSSpacing.xl) {
            // Whole centimetres: a label every 10, a half tick every 5.
            DSRulerPicker(value: $height, in: 120...220, accessibilityLabel: "Height")
            // Your own needle colour.
            DSRulerPicker(value: $tip, in: 0...30, accent: DSColors.secondary,
                          accessibilityLabel: "Tip, percent")
            // Dimmed and inert.
            DSRulerPicker(value: $tip, in: 0...30).disabled(true)
        }
    }
}
```

## Behavior

- Notches sit 10 pt apart. Every notch has a short tick, every fifth a half-height one and every tenth a tall, labelled one. Ticks are counted from zero, so `35...200` still has its labels on 40, 50, 60. Labels use as many decimals as `step` needs.
- Dragging left brings higher values under the needle. The tape follows the finger 1:1 and the binding moves notch by notch as you drag.
- Let go and the tape carries on with the flick's momentum (SwiftUI's predicted end of the drag), then springs (`springSmooth`) onto the nearest notch. A slow release just snaps, and so does a finger that rests for 0.08 s or more before lifting: the tape stays where you put it. The tape stops at both ends: no ticks are drawn past the bounds.
- Set the binding yourself (a preset button) and the tape springs there.
- Haptics: a `.selection` tick for every notch that passes the needle while the finger is down, and a firm `.rigid` detent on arriving at either end (instead of the tick). Grabbing the tape is silent. A flick that lands somewhere new ticks once when it lets go.
- Both edges fade out, so the tape reads as running on past the edge. The needle is a capsule with a small shadow.
- The ruler reads left to right in every layout direction, like a physical ruler.
- Reduce Motion: the settle eases (`DSAnimation.fast`) instead of springing, and VoiceOver steps and outside changes jump without animation.
- Disabled (`.disabled(true)`): dimmed to 50% and ignores touches and VoiceOver adjustments.
- Reduce Transparency: nothing changes. Ticks and needle are flat fills.
- Inside a vertical `ScrollView`, a drag that starts on the ruler moves the ruler, not the page.

## Accessibility

- One adjustable element named by `accessibilityLabel`. Swipe up or down to move one notch; each move fires a selection tick.
- The value reads as the number itself ("68.4", "170"), with as many decimals as `step` needs. Put the unit in the label ("Weight, kilograms").
- The tick labels are visual only and hidden from VoiceOver.
- Dynamic Type: the tick labels use `caption1`; your read-out scales with its own `.ds(_:)` style.

## See also

- [DSSlider](DSSlider.md)
- [DSCircularSlider](DSCircularSlider.md)
- [DSStepper](DSStepper.md)
- [All components](../../README.md#components) · [Theming](../../README.md#theming)
