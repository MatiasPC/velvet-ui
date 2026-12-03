# DSButton

A themed text button with optional icon and loading state. It presses down with a spring and taps out a haptic, so every action feels acknowledged.

**Platforms:** iOS 18+ · macOS 15+  ·  **Source:** [`DSButton.swift`](../../Sources/VelvetUI/Components/DSButton.swift)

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

struct ButtonDemo: View {
    @State private var isSaving = false

    var body: some View {
        DSScreen(backdrop: true) {
            VStack(spacing: DSSpacing.md) {
                DSButton("Save changes", icon: "checkmark", isFullWidth: true, isLoading: isSaving) {
                    isSaving = true
                }
                DSButton("Cancel", variant: .ghost) { }
            }
            .dsScreenPadding()
        }
    }
}
```

## Parameters

| Parameter | Type | Default | Description |
|---|---|---|---|
| `title` | `String` | required | Button text (unlabeled first argument). |
| `variant` | `DSButtonVariant` | `.primary` | `.primary`, `.secondary`, `.outline`, `.ghost` or `.destructive`. |
| `size` | `DSButtonSize` | `.medium` | `.small` (36pt pill), `.medium` (44pt), `.large` (52pt). Minimum heights: the button grows with larger text. |
| `icon` | `String?` | `nil` | SF Symbol name shown beside the title. |
| `iconPosition` | `IconPosition` | `.leading` | `.leading` or `.trailing`. |
| `isFullWidth` | `Bool` | `false` | Stretch to the available width. |
| `isLoading` | `Bool` | `false` | Shows a spinner in place of the title (the button keeps its size), fades it slightly and ignores taps. |
| `haptic` | `DSHapticStyle` | `.medium` | Haptic fired on tap. |
| `action` | `() -> Void` | required | Called on tap (trailing closure). |

Icon-only buttons use [`DSIconButton`](DSIconButton.md).

## Variants

| Variant | Look |
|---|---|
| `.primary` | Theme accent fill, `onAccent` text. |
| `.secondary` | Palette secondary fill. |
| `.outline` | Clear fill with an ink outline. |
| `.ghost` | Text only, no fill. |
| `.destructive` | Error-red fill for irreversible actions. |

```swift
struct ButtonVariantsDemo: View {
    var body: some View {
        VStack(spacing: DSSpacing.sm) {
            DSButton("Primary") { }
            DSButton("Secondary", variant: .secondary) { }
            DSButton("Outline", variant: .outline) { }
            DSButton("Ghost", variant: .ghost) { }
            DSButton("Delete account", variant: .destructive, icon: "trash") { }
            DSButton("Next", size: .large, icon: "arrow.right", iconPosition: .trailing) { }
            DSButton("Tag", size: .small) { }
        }
    }
}
```

`.small` is a pill; `.medium` and `.large` use the control corner radius.

## Behavior

- Pressing scales the button down with the shared press spring and releases back on lift. The press lives in a `ButtonStyle`, so a touch that turns into a scroll releases the button instead of leaving it pressed.
- The whole shape takes the tap, a `.ghost` button's clear fill included.
- A haptic fires on tap (`.medium` by default; pass `haptic:` to change it). Don't add another at the call site.
- While `isLoading` is true a spinner replaces the title and icon, but they stay laid out underneath, so a button that isn't full width doesn't shrink to the spinner and jump back. It fades to 80% and ignores taps.
- Under `.disabled(true)` it dims to 50% and ignores taps, like a stock button.

## Accessibility

- VoiceOver reads the button as a standard SwiftUI `Button` whose label is `title`; the icon is decorative. While loading it keeps the title, adds the value "Loading" ("Pay $24.00, Loading") and is read as dimmed.
- Override the spoken label from outside with `.accessibilityLabel("Save your changes")`.
- The title and icon scale with Dynamic Type. The size's height is a minimum, so at larger text sizes the button grows around its label, and a long title wraps, centered, instead of being clipped.

## See also

- [DSIconButton](DSIconButton.md)
- [DSSlideToConfirm](DSSlideToConfirm.md)
- [DSToggle](DSToggle.md)
- [All components](../../README.md#components) · [Theming](../../README.md#theming)
