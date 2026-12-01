# DSWaveform

The scrubber of a voice message, a podcast episode, a voice memo or a recording: a row of bars drawn from the clip's loudness, the played part in the accent. Touch to jump, drag to scrub. Seeing the shape of the clip is how people find the spot they want ("the loud bit after the pause"), which a plain slider can't show.

**Platforms:** iOS 18+ · macOS 15+  ·  **Source:** [`DSWaveform.swift`](../../Sources/VelvetUI/Components/DSWaveform.swift)

## Install

```swift
// Package.swift
.package(url: "https://github.com/MatiasPC/velvet-ui.git", from: "0.2.0")
// target dependencies
.product(name: "VelvetUI", package: "velvet-ui")
```

In Xcode: File → Add Package Dependencies… → paste `https://github.com/MatiasPC/velvet-ui.git`. Inject the theme once at your app root (`@State private var theme = DSTheme(style: .sunset)` + `.dsTheme(theme)`); see [the README](../../README.md#install) for the full setup. Copying sources instead? `velvet.swift add DSWaveform` copies it with the shared core.

## Usage

```swift
import VelvetUI

struct VoiceMessageRow: View {
    let samples: [Double]          // loudness over the clip, oldest first
    @State private var progress = 0.0

    var body: some View {
        DSCard {
            HStack(spacing: DSSpacing.sm) {
                DSIconButton(icon: "play.fill", accessibilityLabel: "Play") { }
                DSWaveform(samples, progress: $progress, duration: 42,
                           accessibilityLabel: "Voice message") { position in
                    seek(to: position * 42)
                }
                Text(Duration.seconds(progress * 42).formatted(.time(pattern: .minuteSecond)))
                    .ds(.numeric)
            }
        }
    }

    private func seek(to seconds: Double) { /* player.seek(to: seconds) */ }
}
```

`samples` can be any loudness measure on any scale (peak or RMS per window, from `AVAudioFile` or your server); only their relative size matters. A few hundred is plenty: they are bucketed to one bar per 6 pt. Drive `progress` from your player while it plays, and seek the player in the trailing `onSeek` closure. The waveform draws no time: show it beside, in your own format. It fills the width it is offered and is a fixed 48 pt tall.

## Parameters

| Parameter | Type | Default | Description |
|---|---|---|---|
| `samples` | `[Double]` | required | Loudness over the clip, oldest first. Unlabelled. Negative values count by their size, non-finite ones as silence. No samples draws a row of dots. |
| `progress` | `Binding<Double>` | required | The playhead, `0...1`. Out-of-range values are drawn clamped. Follows the finger while scrubbing. |
| `duration` | `TimeInterval?` | `nil` | The clip's length in seconds. VoiceOver then reads the time ("0:21 of 0:42") and steps in seconds; `nil` reads a percentage. |
| `accent` | `Color?` | `nil` | Colour of the played part and the playhead. Defaults to the theme accent. |
| `accessibilityLabel` | `String` | `"Waveform"` | What VoiceOver calls it ("Voice message"). |
| `onSeek` | `((Double) -> Void)?` | `nil` | Runs once with the new position when a scrub ends or VoiceOver moves it. Seek your player here. |

## Variants

```swift
struct WaveformVariantsDemo: View {
    let samples: [Double]
    @State private var progress = 0.25

    var body: some View {
        VStack(spacing: DSSpacing.lg) {
            // No duration: VoiceOver reads a percentage.
            DSWaveform(samples, progress: $progress)
            // Your own colour for the played part and the playhead.
            DSWaveform(samples, progress: $progress, accent: DSColors.secondary,
                       accessibilityLabel: "Episode")
            // Dimmed and inert.
            DSWaveform(samples, progress: $progress).disabled(true)
        }
    }
}
```

## Behavior

- Bars are 4 pt wide, 2 pt apart, spread evenly over the width and centred vertically. Each bar shows the loudest sample in its share of `samples`, relative to the loudest sample overall; with fewer samples than bars, a sample covers several bars. A silent bar is a dot.
- The played part is drawn in the accent, the rest in the tertiary text tone. The fill edge is smooth: a bar under the playhead is part accent, part rest.
- Touch anywhere to jump there; drag to scrub, past either end and it holds at the end. While the finger is down a slim accent playhead appears and the bars within 40 pt of the finger swell up to 30% taller, like a loupe.
- While scrubbing, `progress` follows the finger and the waveform ignores outside writes (a playback timer), so the two never fight. When the finger lifts, or the system takes the touch away, `onSeek` runs once with the final position.
- On appear, the bars grow from dots on `springSmooth`.
- Haptics: a `.selection` tick when the finger catches the playhead and a firm `.rigid` detent on arriving at either end. Nothing in between, so scrubbing never buzzes.
- Time runs left to right in every layout direction, like the system's own audio waveforms.
- Reduce Motion: no entrance growth and no loupe; the playhead still appears and the fill follows the finger exactly.
- Disabled (`.disabled(true)`): dimmed to 50% and ignores touches and VoiceOver adjustments.
- Reduce Transparency: nothing changes. Bars and playhead are flat fills.
- Inside a vertical `ScrollView`, a drag that starts on the waveform scrubs it, as with `DSSlider`.

## Accessibility

- One adjustable element named by `accessibilityLabel`. With a `duration`, the value is the time ("0:21 of 0:42") and a swipe up or down moves a tenth of the clip in whole seconds, between 1 and 5 seconds. Without one, the value is a percentage and a swipe moves 5%. Each swipe fires a selection tick and calls `onSeek`.
- The bars are visual only.
- Dynamic Type: the waveform has no text; your read-out scales with its own `.ds(_:)` style.

## See also

- [DSAudioBars](DSAudioBars.md), the live "sound is playing" equaliser
- [DSSlider](DSSlider.md)
- [All components](../../README.md#components) · [Theming](../../README.md#theming)
