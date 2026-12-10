# dsSurge

A deep haptic swell and a field of light that rise and fall together, played whenever a trigger value changes — the premium-onboarding "something is starting" moment, felt as much as seen. One curve drives both: the Core Haptics vibration and the light can't drift apart.

**Platforms:** iOS 18+ · macOS 15+ (visuals only — Macs have no haptic actuator)  ·  **Status:** beta  ·  **Source:** [`DSSurge.swift`](../../Sources/VelvetUI/Animation/DSSurge.swift), [`DSSurgeCurve.swift`](../../Sources/VelvetUI/Motion/DSSurgeCurve.swift)

## Install

```swift
// Package.swift
.package(url: "https://github.com/MatiasPC/velvet-ui.git", from: "0.2.0")
// target dependencies
.product(name: "VelvetUI", package: "velvet-ui")
```

In Xcode: File → Add Package Dependencies… → paste `https://github.com/MatiasPC/velvet-ui.git`. Inject the theme once at your app root (`@State private var theme = DSTheme(style: .sunset)` + `.dsTheme(theme)`); see [the README](../../README.md#install) for the full setup.

## Usage

```swift
import VelvetUI

struct SurgeOnboardingDemo: View {
    @DSThemed private var theme
    @State private var step = 0

    var body: some View {
        DSScreen(backdrop: true) {
            VStack(spacing: DSSpacing.xxl) {
                Image(systemName: "sparkles")
                    .dsTextStyle(.largeTitle, color: theme.onAccent)
                    .padding(DSSpacing.xl)
                    .background(Circle().fill(theme.accent))
                    .dsSurge(.rise, trigger: step)
                DSButton("Next") { step += 1 }
            }
        }
    }
}
```

## Parameters

| Parameter | Type | Default | Description |
|---|---|---|---|
| `curve` | `DSSurgeCurve` | `.rise` | The envelope: a preset or your own keyframes. |
| `trigger` | `Equatable` | required | Each change plays the curve from the start. It does not play on first appearance. |
| `tint` | `Color?` | `nil` | One color for halo and motes. Defaults to the theme accent and ink. |

## Presets

| Preset | Shape | Duration | Pop |
|---|---|---|---|
| `.rise` | Builds from nothing to full, accelerating | 2.4s | at the end |
| `.fall` | Starts full and sinks away | 1.6s | none |
| `.charge` | Eases to a held hum, swells the last stretch | 3.0s | at the end |

## Variants

Your own curve: keyframes of progress → intensity (both `0...1`), a duration, a sharpness (`0.05...0.2` — lower is deeper) and an optional pop.

```swift
struct SurgeHeartbeatDemo: View {
    @State private var beats = 0

    private let heartbeat = DSSurgeCurve(
        keyframes: [.init(0, 0), .init(0.08, 0.9), .init(0.18, 0.15), .init(0.26, 1), .init(0.4, 0.2), .init(1, 0)],
        duration: 1.8,
        sharpness: 0.18
    )

    var body: some View {
        DSButton("Beat") { beats += 1 }
            .dsSurge(heartbeat, trigger: beats, tint: DSColors.error)
    }
}
```

Let a held finger drive the curve with [DSHoldToConfirm](DSHoldToConfirm.md)'s `surge:` parameter: the hum deepens as the ring charges, closing it pops, and letting go early sinks hum, light and ring back together.

```swift
struct SurgeHoldDemo: View {
    var body: some View {
        DSHoldToConfirm("Hold to begin", icon: "sparkles", confirmedLabel: "Let's go", surge: .charge) {
            await startOnboarding()
        }
    }

    private func startOnboarding() async {}
}
```

## Behavior

- **One curve, two senses.** The curve's keyframes become Core Haptics intensity-control points one for one, under a single deep continuous event. The light samples the same keyframes, the same way, every frame from the same start instant. Intensity sets mote density, speed and size and the halo's strength; the content swells by up to 4%.
- **The pop** is a separate strong transient, so the intensity curve can't soften it. A radial burst of light fires at the same moment.
- Motes gather inward while the curve builds and drift outward while it falls. They follow the view's outline as a capsule: a circle for square content, a pill for wide content.
- After the end, the halo eases out over 0.45s.
- Changing the trigger mid-surge restarts it.
- Nothing ticks while idle: the timeline runs only while a surge is live or motes are fading, and an inactive scene draws nothing.

## Accessibility

- Reduce Motion: the haptic stays but runs at 60% of its duration; the motes and the content swell are dropped, leaving only the halo fading in and out.
- Reduce Transparency: no motes.
- The light layer is hidden from VoiceOver and never takes touches.
- Haptics need a physical iPhone. The simulator, most iPads and Macs report no haptics; there the light runs alone.

## See also

- [DSHoldToConfirm](DSHoldToConfirm.md)
- [dsConfetti](DSConfetti.md)
- [Motion](Motion.md)
- [All components](../../README.md#components) · [Theming](../../README.md#theming)
