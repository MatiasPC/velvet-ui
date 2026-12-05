# DSSignaturePad

A place to sign with a finger: accepting a delivery, a rental agreement, a consent or waiver form, a tab at a counter. The pad is a flat wash with a signing line. The ink thickens when the pen slows down and thins when it speeds up, so a signature looks written rather than plotted. A Clear button appears once there is ink. The strokes live in a `DSSignature` you own, which can gate a Submit button, undo, save a draft and export a transparent image for upload.

**Platforms:** iOS 18+ · macOS 15+  ·  **Source:** [`DSSignaturePad.swift`](../../Sources/VelvetUI/Components/DSSignaturePad.swift)

## Install

```swift
// Package.swift
.package(url: "https://github.com/MatiasPC/velvet-ui.git", from: "0.2.0")
// target dependencies
.product(name: "VelvetUI", package: "velvet-ui")
```

In Xcode: File → Add Package Dependencies… → paste `https://github.com/MatiasPC/velvet-ui.git`. Inject the theme once at your app root (`@State private var theme = DSTheme(style: .sunset)` + `.dsTheme(theme)`); see [the README](../../README.md#install) for the full setup. Copying sources instead? `velvet.swift add DSSignaturePad` copies it with the shared core and `DSButton` (for the Clear button).

## Usage

```swift
import VelvetUI

struct DeliverySignature: View {
    @State private var signature = DSSignature()

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                Text("Sign to accept delivery").ds(.title3)
                DSSignaturePad(signature: $signature)
                DSButton("Accept", isFullWidth: true) {
                    if let image = signature.cgImage(color: .black) {
                        upload(image)
                    }
                }
                .disabled(signature.inkLength < 40)   // a stray tap isn't a signature
            }
        }
    }

    private func upload(_ image: CGImage) { /* encode as PNG and send */ }
}
```

The pad fills the width it is offered and is at least 160 pt tall. Outside a `ScrollView` it also takes the height it is offered, so give it a `.frame(height:)` when it shares a screen. Gate your Submit button on `inkLength` (points of pen travel) rather than `isEmpty`, so a stray tap doesn't count as a signature. `cgImage(color:scale:)` gives you the ink alone, cropped and on a transparent background. Pass a fixed colour there, because the image outlives the theme and the colour scheme.

## Parameters

| Parameter | Type | Default | Description |
|---|---|---|---|
| `signature` | `Binding<DSSignature>` | required | The strokes. Start with `DSSignature()`. A stroke is added when the finger lifts. |
| `placeholder` | `String` | `"Sign here"` | The prompt under the signing line while the pad is empty. |
| `color` | `Color?` | `nil` | The ink. Defaults to the theme's primary text colour. |
| `accessibilityLabel` | `String` | `"Signature"` | What VoiceOver calls the pad. |

### `DSSignature`

| Member | Description |
|---|---|
| `init()` | An empty signature. |
| `strokes: [DSSignatureStroke]` | Every stroke, oldest first. Read-only. Each has `points: [CGPoint]` in the pad's coordinates. |
| `isEmpty: Bool` | No ink at all. |
| `inkLength: CGFloat` | How far the pen travelled, in points. A tap is 0; a short initial is around 100. |
| `bounds: CGRect` | The box around the ink, including half the widest line. `.zero` when empty. |
| `clear()` / `undo()` | Remove everything, or the last stroke. |
| `cgImage(color:scale:)` | The ink cropped to `bounds` plus 8 pt, transparent, at `scale` (default 3). `nil` when empty. Main actor. |

`DSSignature` is `Equatable`, `Sendable` and `Codable`, so you can keep a draft across launches.

## Variants

```swift
struct SignaturePadVariantsDemo: View {
    @State private var signature = DSSignature()

    var body: some View {
        VStack(spacing: DSSpacing.lg) {
            // Your own prompt, ink and VoiceOver name, and a taller pad.
            DSSignaturePad(signature: $signature, placeholder: "Initial here",
                           color: DSColors.secondary, accessibilityLabel: "Initials")
                .frame(height: 220)
            // Your own Undo, next to the built-in Clear.
            DSButton("Undo", variant: .ghost, size: .small) { signature.undo() }
                .disabled(signature.isEmpty)
            // Dimmed and inert, e.g. after submitting.
            DSSignaturePad(signature: $signature).disabled(true)
        }
    }
}
```

## Behavior

- The pad is a `theme.subtleFill` wash with a specular edge (no border), radius `DSRadius.surface`. A signing line with an "×" sits near the bottom, and the placeholder below it fades out as soon as ink starts.
- Ink is 1.5 to 5 pt wide. Each touch sample sets a target width from the pen's speed (5 pt at rest, 1.5 pt at 1,200 pt/s or faster), and the width moves 30% of the way to it per sample, so jittery touches still draw an even line. Samples closer than 1 pt to the last one are dropped.
- Between samples the line is a quadratic curve through the midpoints, so it has no corners. A tap leaves a round dot (the dot on an "i").
- Ink stays inside the pad: a finger that slides off draws along the edge.
- The stroke in progress is drawn on top and joins the binding when the finger lifts, or when the system takes the touch away. Changing the binding yourself (`clear()`, `undo()`, restoring a draft) redraws at once.
- Clearing fades the ink out on `DSAnimation.fast`. The Clear button springs in and out (`springSnappy`).
- Haptics: one `.soft` tick when ink first touches an empty pad. The Clear button fires its own `.light`. Nothing while drawing.
- Ink runs in the pad's own coordinates in every layout direction.
- Reduce Motion: no fade on clear and no spring on the Clear button; the ink simply goes.
- Disabled (`.disabled(true)`): dimmed to 50%, ignores touches, and hides the Clear button.
- Reduce Transparency: nothing changes. The pad is a flat fill with no blur.
- Inside a vertical `ScrollView`, a drag that starts on the pad draws instead of scrolling.

## Accessibility

- The pad is one element named by `accessibilityLabel`, with the value "Empty" or "Signed", a hint ("Double-tap, then sign with one finger.") and a **Clear** action while there is ink.
- On iOS it is a direct-touch area that needs activation: a VoiceOver user double-taps it, then signs with a finger as if VoiceOver were off.
- The Clear button is its own element, "Clear signature".
- Dynamic Type: the placeholder and the "×" scale with `.footnote`. Ink is drawn in points and doesn't scale.
- A signature can't be typed. If your flow allows it, offer a typed-name alternative next to the pad.

## See also

- [DSSlideToConfirm](DSSlideToConfirm.md) and [DSHoldToConfirm](DSHoldToConfirm.md), to confirm without a signature
- [DSButton](DSButton.md)
- [All components](../../README.md#components) · [Theming](../../README.md#theming)
