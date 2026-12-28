# Components reference

> Looking for usage? Each component has a page with a copyable snippet, parameters and accessibility notes in [`docs/components/`](components/). This file is the maintainers' reference: status, restyle backlog and implementation notes.

One section per component: what it is for, the public API, variants and states, motion and haptics, theming notes, and anything known to be missing. Keep this file in sync with the code — a component change without a doc change is not done.

Conventions that apply to every component:
- Colors come from `@DSThemed`. Parameters typed `Color? = nil` follow the theme when nil.
- Press states use `DSPress.scale` (0.96) or `DSPress.iconScale` (0.88) with `DSPress.animation`.
- Haptics fire inside the component; don't add another on the call site. The exception is the bare `DSToast` view, which fires none; `.dsToast` fires it for you.
- Status: ✅ complete · 🧪 v0.2 glass restyle applied · ⏳ restyle pending (works, still v0.1 look).

---

## DSButton  🧪 (colors) ⏳ (glass secondary/outline)

`Components/DSButton.swift`. Text button with icon, loading state, full-width option.

```swift
DSButton(_ title: String,
         variant: DSButtonVariant = .primary,   // .primary .secondary .outline .ghost .destructive
         size: DSButtonSize = .medium,          // .small 36pt pill · .medium 44pt · .large 52pt
         icon: String? = nil, iconPosition: IconPosition = .leading,
         isFullWidth: Bool = false, isLoading: Bool = false,
         haptic: DSHapticStyle = .medium,
         action: @escaping () -> Void)
```

| Variant | Fill | Text |
|---|---|---|
| `.primary` | `theme.accent` + (pending) `.glow` | `theme.onAccent` |
| `.secondary` | `palette.secondary` (pending: `.glassThin`) | `palette.textOnPrimary` |
| `.outline` | clear + 1.5pt `ink` stroke (pending: wash + edge) | `theme.ink` |
| `.ghost` | none | `theme.ink` |
| `.destructive` | `palette.error` | `palette.textOnPrimary` |

Motion: press → `DSPress.scale`; loading dims to 0.8 and disables. Haptic on tap (configurable).
Corners: `.small` → `DSCorner.chip`; `.medium` / `.large` → `DSCorner.control` (concentric with the container on iOS / macOS 26, never under 12 — a full-width button at the foot of a sheet follows the sheet's curve).

**DSIconButton**: `DSIconButton(icon:size: 44,color: Color? = nil,haptic: .light,accessibilityLabel: String? = nil,action:)`. Color defaults to `palette.textPrimary`; press uses `DSPress.iconScale`. Icon-only, so pass `accessibilityLabel` ("Share"); when nil VoiceOver falls back to the SF Symbol's own description.

Notes: icon font sizes (12 / 14) are still literals — candidate for a `DSIconSize` token when a third component needs it.

---

## DSCard  🧪

`Components/DSCard.swift`. The reference glass surface.

```swift
DSCard(style: DSCardStyle = .elevated,          // .flat .elevated .outlined
       padding: CGFloat = DSSpacing.md,
       cornerRadius: CGFloat = DSRadius.card) { content }

DSCard(style:, padding:, corner: DSCorner) { content }   // e.g. .nestedSurface inside a card
```

Every style publishes its shape as the container for concentric corners inside it (iOS / macOS 26+), so a `DSButton` or `DSTextField` in the card resolves against it. A nested card should use `corner: .nestedSurface` rather than a fixed 16.

| Style | Surface | Edge | Shadow |
|---|---|---|---|
| `.elevated` | `.glass` (thinMaterial) | yes | `.md` |
| `.outlined` | `.glassThick` (regularMaterial) | yes | none |
| `.flat` | `theme.subtleFill` (wash on backdrop, `backgroundSecondary` otherwise) | no | none |

**DSInteractiveCard**: same params + `haptic: .light` + `action`. Press → `DSPress.scale`.

**DSImageCard**: `DSImageCard(imageURL: URL? = nil, imageName: String? = nil, title:, subtitle: String? = nil, badge: String? = nil, cornerRadius: DSRadius.card)`. Loads `imageURL` with `AsyncImage`, shimmer placeholder, badge in `accent`/`onAccent`, edge highlight on the image.

Previews: light, dark, and a no-backdrop fallback. Theming notes: put the screen on `.dsBackdrop()` (or `DSScreen(backdrop: true)`) — without it, `.elevated` still works but reads as a plain elevated card.

---

## DSFlipCard  🧪

`Components/DSFlipCard.swift`. A two-sided glass card that turns over in 3D.

```swift
DSFlipCard(axis: DSFlipAxis = .horizontal,       // .horizontal (y) · .vertical (x)
           style: DSCardStyle = .elevated,
           padding: CGFloat = DSSpacing.md,
           cornerRadius: CGFloat = DSRadius.card,
           flipOnTap: Bool = true,
           haptic: DSHapticStyle? = .rigid) { front } back: { back }

// Controlled: same params plus a leading `isFlipped: Binding<Bool>`.
DSFlipCard(isFlipped: $revealed, axis: .vertical) { front } back: { back }
```

Each face is a `DSCard` (depends on it). The turn is one `DSAnimation.springSmooth` about `axis` with `perspective` 0.5. A single animated angle runs through an inner `Animatable` container (`DSFlipFaces`); the faces swap on the `angle >= 90` threshold, so the hand-off lands at the edge for any animation, spring included — no opacity cross-fade, no ghosting. The back face is pre-rotated 180° about the same axis so it reads correctly once flipped. The haptic (`.rigid`, `nil` for none) fires from `onChange(of: isFlipped)`, so tap and binding-driven flips both get it as the turn starts. Both faces are laid out by a small `Layout` at the larger face's size (they fill it), and the face that is not showing has hit testing off.

Motion: under Reduce Motion the card never turns (the back face is not pre-rotated) and the faces crossfade with `DSAnimation.fast`. No `compositingGroup()`: it is unnecessary once the faces never overlap, and it risks changing how the glass material samples the backdrop.

Accessibility: with `flipOnTap` the card is one combined element with `.isButton`, hint "Double tap to flip" and a Front/Back side value; the hidden face is `.accessibilityHidden`. With `flipOnTap: false` no button semantics are added, so faces keep their own hit testing — the documented path for a face with its own controls.

Previews: light and dark on `.dsBackdrop()`, a tap-to-flip stat card and a binding-driven vertical card.

## DSTiltCard  ✅

`Components/DSTiltCard.swift`. A glass card that tips in 3D toward the finger as you drag, with a specular sheen sliding across the surface, then springs back on release.

```swift
DSTiltCard(maxTilt: Angle? = nil,                // peak rotation at the edge of the drag; nil = 12°
           padding: CGFloat = DSSpacing.md,
           cornerRadius: CGFloat = DSRadius.card,
           haptic: DSHapticStyle? = .soft) { content }
```

Drag tilts the card around both axes (clamped at `maxTilt` once the drag passes ~120 pt); the sheen fades in with the tilt and the shadow deepens from `.lg` to `.xl` while held. Tracking is un-animated (1:1 with the finger); release or a cancelled touch springs it flat with `DSAnimation.springGentle`. The gesture is `simultaneousGesture`, so the card never blocks an enclosing `ScrollView` and buttons inside keep their taps; a `@GestureState` flag catches the cancelled case that `onEnded` misses. A `.soft` haptic fires once as the touch begins (`nil` for none). Under Reduce Motion the card never rotates, the shadow does not lift and the sheen stays put, only fading in while held. Decoration only — for a tappable surface use `DSInteractiveCard`.

---

## DSTextField / DSSearchBar  🧪 (colors) ⏳ (wash + focus glow)

`Components/DSTextField.swift`.

```swift
DSTextField(label: String = "", placeholder: String, icon: String? = nil,
            text: Binding<String>,
            state: DSTextFieldState = .normal,   // .normal .focused .error(String) .success .disabled
            isSecure: Bool = false)
DSSearchBar(placeholder: String = "Search", text: Binding<String>)
```

States: real focus (not `.focused`, which looks like `.normal`) tints icon and border with `theme.ink`; `.error` shows message + red icon; `.success` shows a check; `.disabled` at 0.5 opacity. Height 48 (search 44) — literal, candidate for a control-height token. Clear button in the search bar fires `.light`.

Pending restyle: background `subtleFill`, focus → `.dsFocusGlow(theme.ink)`, no stroke.


Corners: the field is `DSCorner.control` — concentric with its card or sheet on iOS / macOS 26, never under 12.

---

## DSCodeField  🧪 (colors) ⏳ (wash boxes)

`Components/DSCodeField.swift`. OTP / verification input.

**Accessibility:** VoiceOver lands on the hidden field that owns the keyboard: "Verification code", value like "1 2 3, 3 of 6 digits" (+ ", incorrect code" / ", verified"). Boxes and caret are hidden. Override with `.accessibilityLabel(...)`.

```swift
DSCodeField(length: Int = 6, code: Binding<String>,
            state: DSCodeFieldState = .normal,   // .normal .error .success
            boxHeight: CGFloat = 56,
            onComplete: ((String) -> Void)? = nil)
```

Hidden `TextField` owns the keyboard and SMS autofill (`.oneTimeCode`, iOS only). Active box scales 1.04 with `springSnappy`, blinking caret in `theme.ink`, per-digit `.light` haptic, `.error` shakes + `.error` haptic, `.success` fires `.success`. Digits only, clamped to `length`.

---

## DSBadge / DSCountBadge / DSAvatar  🧪 (colors) ⏳ (glass outline)

`Components/DSBadge.swift`.

```swift
DSBadge(_ text: String, color: Color? = nil, variant: DSBadgeVariant = .soft)  // .filled .soft .outline
DSCountBadge(count: Int, color: Color? = nil)      // hides at 0, "99+" cap; color defaults to palette.error
DSAvatar(name: String, imageURL: URL? = nil, size: CGFloat = 40)
```

Badge with default color: `.filled` = `accent`/`onAccent`, `.soft` = accent 12 % + `ink`, `.outline` = `ink` stroke (pending: `.glassThin` + edge). With a custom color the color itself is used for text on soft/outline and `textOnPrimary` on filled.
Avatar: `AsyncImage` when `imageURL` is set, initials on `accent` 15 % otherwise; initials in `theme.ink`.

---

## DSAvatarGroup  ✅

`Components/DSAvatarGroup.swift`. Overlapping facepile of `DSAvatar`s with a "+N" overflow bubble.

```swift
DSAvatarGroup(members: [DSAvatarGroup.Member], maxVisible: Int = 4, size: CGFloat = DSSpacing.xxxl,
              overlap: CGFloat = 0.25, haptic: DSHapticStyle? = .light, action: (() -> Void)? = nil)
DSAvatarGroup(names: [String], …same…)
DSAvatarGroup.Member(id: String? = nil, name: String, imageURL: URL? = nil)   // id defaults to name
```

The first person is on top. When there are more people than `maxVisible` (minimum 2) the last slot becomes a "+N" bubble (the same accent wash as `DSAvatar`'s initials, text in `theme.ink`). **Separation is a cut-out, not a ring:** each avatar has a circle of `size + 2 × DSSpacing.xxxs` erased where the previous one overlaps (`mask` + `destinationOut` in a `compositingGroup`), so the gap shows whatever is behind the group and nothing is stroked or filled in a background colour. The cut-out mirrors in right-to-left layouts. Avatars pop in with `dsPopIn` (fade only under Reduce Motion), staggered 0.06 s. VoiceOver: one element, "Ana, Ben and 3 others" (the people drawn, then a count of the rest); with `action` it is a button with a press dip and a light haptic.

---

## DSListCell / DSSectionHeader / DSDivider  ✅

`Components/DSList.swift`.

```swift
DSListCell(title:, subtitle: String? = nil, leading: { }, trailing: { }, action: (() -> Void)? = nil)
DSSectionHeader(_ title: String, action: String? = nil, onAction: (() -> Void)? = nil)
DSDivider(inset: CGFloat = 0)
```

A cell with an `action` becomes a button with a chevron and a `.light` haptic. Section header action text uses `theme.ink`. Wrap groups of cells in a `DSCard` for the glass look.

---

## DSToast / DSEmptyState  🧪 (colors) ⏳ (edge + radius 16)

`Components/DSToast.swift`, `Components/DSToastPresenter.swift`.

**Accessibility:** One element reading "Success: <message>" (Success/Error/Warning/Info); icon hidden. The toast is announced on appear without moving focus. Override with `.accessibilityLabel(...)`. The presenter adds a "Dismiss" action.

```swift
DSToast(_ message: String, type: DSToastType = .info,   // .success .error .warning .info
        actionTitle: String? = nil, action: (@MainActor () -> Void)? = nil)
DSEmptyState(icon:, title:, message:, actionTitle: String? = nil, action: (() -> Void)? = nil)

// Presenter: bind an optional value to the screen
DSToastValue(_ message: String, type: DSToastType = .info, duration: Double = 2.5,  // duration <= 0 = sticky
             actionTitle: String? = nil, action: (@MainActor () -> Void)? = nil)  // "Undo"
DSToastEdge { case top, bottom }
func dsToast(_ toast: Binding<DSToastValue?>, edge: DSToastEdge = .top) -> some View
```

Toast already sits on `.ultraThinMaterial` (solid under Reduce Transparency) with `.lg` shadow. `DSToast` is just the banner; `.dsToast` is how you show one (below). `DSToastType.haptic` is internal: the presenter fires it, and a bare `DSToast` leaves it to the caller (mapping in [DSToast.md](components/DSToast.md)). Empty state uses a `DSButton` for the CTA.

### Toast presenter  ✅

`.dsToast($toast, edge:)` overlays the banner on the view it modifies, so apply it at the screen root.

- **Present / replace / dismiss.** Assign a `DSToastValue` to show it, a new one to replace it, `nil` to dismiss. Each value has its own identity, so presenting the same text twice works. A replacement is a cut, never a cross-fade: the old banner is removed instantly (identity transition on the `.id`-keyed `DSToast`) and the animation is keyed on *presence*, so two glass banners never overlap.
- **Auto-dismiss.** A `.task(id: toast?.id)` waits `duration` and clears the binding only if the same toast is still showing. A replacement restarts it, and a dismissal or flick cancels it. `duration <= 0` (or not finite) is sticky.
- **Motion.** Slides from `edge` with `.move` + opacity on `springGentle`. Drag toward the edge to flick it away (past `DSSpacing.xl`, or a flick that projects past `DSSpacing.massive`); otherwise it springs back on `springSnappy`. Dragging inward resists at 0.2×. Under Reduce Motion the slide is a `DSAnimation.fast` fade.
- **Haptics.** `DSToastType.haptic` fires when a toast appears (success/error/warning notification haptics, info `.light`).
- **Accessibility.** The `.id` re-mounts `DSToast` per presentation, so VoiceOver announces replacements too. A "Dismiss" accessibility action clears it without a drag.
- **Action.** With an `actionTitle` and `action`, the banner shows a trailing text button (`theme.ink`, 44 pt touch area, `.light` tap). A tap runs the action, then clears the toast only if it's still the one showing, so an action that presents a confirmation keeps it. An action toast waits at least `DSToastLogic.actionMinimumDuration` (5 s), and never dismisses itself while VoiceOver runs. VoiceOver gets the action by name on the one element.
- Stack two modifiers (one per edge, each with its own binding) to run a top and a bottom toast independently.


Corners: the toast is `DSCorner.control` — near the screen corners on iOS / macOS 26 it follows their curve; otherwise 12.

---

## DSSegmentedControl  🧪 (colors) ⏳ (glass track)

`Components/DSSegmentedControl.swift`. Generic over `Hashable`.

**Accessibility:** Container with one button per segment, labelled with its title, `selected` trait on the active one; icons hidden when a title exists. Double-tap selects with the same haptic as tap.

```swift
DSSegmentedControl(selection: Binding<Value>, segments: [DSSegment<Value>],
                   style: DSSegmentedControlStyle = .pill,   // .pill .underline
                   accent: Color? = nil, haptic: DSHapticStyle = .selection)
DSSegmentedControl(selection: Binding<String>, options: [String], style:, accent:, haptic:)
DSSegment(_ title: String, value: Value, icon: String? = nil)
```

Indicator slides with `matchedGeometryEffect` + `springSnappy`. Underline indicator uses `accent ?? theme.accent`; selected label uses `accent ?? theme.ink`. Selecting the current value does nothing (no haptic).

---

## DSRadioGroup  ✅

`Components/DSRadioGroup.swift`. Single-select from a vertical list of options, generic over any `Hashable` value. Fills the gap between `DSSegmentedControl` (one of a few side-by-side modes) and `DSCheckbox` (many independent flags): "choose exactly one of several".

**Accessibility:** Each row is a button labelled "Title, subtitle" with value "N of M" and the selected trait while chosen; picking a row posts an announcement ("Pro, selected"). The group is a container: label it with `.accessibilityLabel("Plan")`.

```swift
DSRadioGroup(selection: Binding<Value>, options: [DSRadioOption<Value>],
             accent: Color? = nil, haptic: DSHapticStyle = .rigid)
DSRadioGroup(selection: Binding<String>, options: [String], accent:, haptic:)   // value == label
DSRadioOption(_ title: String, value: Value, subtitle: String? = nil, icon: String? = nil)
```

The indicator is `DSCheckbox`'s sibling: a 24 pt filled ring (outer disc `palette.textSecondary`, 3:1 or better on the card; inner disc `palette.backgroundElevated`) with `dsWashEdge`, an accent layer that pops in (`springBouncy`, fade on `fast`) and an inner `onAccent` dot that grows a beat later (`textOnPrimary` on a custom `accent`). A `theme.subtleFill` highlight (`DSCorner.control`, concentric with the group's container, with `dsWashEdge`) slides to the chosen row with `matchedGeometryEffect` + `springSmooth`, resizing between rows with and without a subtitle. All of it follows `selection`, so a change from outside animates too. The haptic (`.rigid`, same as the checkbox) fires on a change only; reselecting does nothing. Rows are at least 44 pt tall and fully tappable; press dips the row with `DSPress.scale`. Disabled: 0.5 opacity. Reduce Motion: no pop, growth or slide; indicators and highlight crossfade in place (the rows are not matched).

---

## DSChip / DSChipGroup  ✅ 🧪

`Components/DSChip.swift`. `DSChipGroup` is generic over `Hashable`: selectable pill chips on [`DSFlowLayout`](#dsflowlayout), single or multiple selection. Built glass-native for v0.2. Depends on `DSFlowLayout`.

**Accessibility:** Container of buttons, each labelled with its title and `selected` when active; a leading icon is decorative and hidden from VoiceOver. Labels use the `buttonSmall` text style (`dsTextStyle`) and scale with Dynamic Type.

```swift
DSChip(_ title: String, icon: String? = nil, isSelected: Bool = false,
       accent: Color? = nil, haptic: DSHapticStyle = .selection, action: () -> Void)
DSChipGroup(_ items: [DSChipItem<Value>], selection: Binding<Set<Value>>,   // multiple
            spacing: CGFloat = DSSpacing.xs, accent: Color? = nil)
DSChipGroup(_ items: [DSChipItem<Value>], selection: Binding<Value?>, ...)  // single: tap selected to clear
DSChipGroup(_ options: [String], selection: Binding<Set<String>>, ...)      // String shortcut (also Binding<String?>)
DSChipItem(_ title: String, value: Value, icon: String? = nil)
```

Selected chips crossfade `theme.subtleFill` → `accent ?? theme.accent` with `springSnappy` (a quick `fast` fade under Reduce Motion) and a `.sm` lift; selecting ticks `.selection`. `DSFlowLayout` wraps chips onto new lines — no borders, no horizontal scroll. Press feedback is a `ButtonStyle` (`DSPress.scale`), not a `DragGesture`, so a touch that turns into a scroll releases the chip. Disabled chips dim to half opacity. The selection toggling is pure and unit-tested (`DSChipGroup.toggled`).

---

## DSToggle  🧪 (colors) ⏳ (wash track + glow)

`Components/DSToggle.swift`.

**Accessibility:** One switch element: label text, value "On"/"Off", toggle trait; dimmed when disabled. Override the label with `.accessibilityLabel(...)`, especially for label-less toggles.

```swift
DSToggle(_ label: String? = nil, isOn: Binding<Bool>,
         size: DSToggleSize = .medium,      // .small 42×26 · .medium 51×31
         onColor: Color? = nil,             // defaults to theme.accent
         haptic: DSHapticStyle = .rigid)
```

Knob springs with `springSnappy`; respects `.disabled` (0.5 opacity, no haptic). Accessibility value On/Off.

---

## DSCheckbox  ✅

`Components/DSCheckbox.swift`. The selection control `DSToggle` is not: a checkbox answers "is this one picked?" in lists, forms and consent rows, where the switch answers "on or off?" for a setting.

**Accessibility:** One element: the label text, value "Checked"/"Unchecked", the toggle trait plus the selected trait while checked; dimmed when disabled. Label-less boxes need `.accessibilityLabel(...)`.

```swift
DSCheckbox(_ label: String? = nil, isOn: Binding<Bool>,
           size: DSCheckboxSize = .medium,   // .small 20 · .medium 24 · .large 28
           onColor: Color? = nil,            // defaults to theme.accent
           haptic: DSHapticStyle = .rigid)
```

The empty box is a filled ring (outer fill `palette.textSecondary`, 3:1 or better on the card; inner fill `palette.backgroundElevated`) with the specular `dsWashEdge`, never a stroke. A bare wash was invisible on glass. The checked state is a separate accent layer on top: it springs up from 0.55 with `springBouncy` and fades in on `DSAnimation.fast`, while the checkmark (one stroke, `trim`med) draws on a beat later (`springSmooth`, 0.06 s delay). On uncheck the tick undraws at once (`micro`) as the layer shrinks (`springSnappy`) and fades. All of it is derived from `isOn`, never from `onAppear`, so a checkbox that re-enters a lazy list already checked shows a finished tick instead of replaying the draw. The tick is `theme.onAccent` on the accent and `palette.textOnPrimary` on a custom `onColor`. No glow: `.glow` is reserved for the primary CTA.

The control lays out at least 44×44 pt at every size (`.small` shrinks the box, not the row), and the label is part of the hit target. The haptic fires on the tap, which is also when the box starts to pop. Press dips the row with `DSPress.scale` toward its leading edge (the lone box uses `iconScale`). Respects `.disabled` (0.5 opacity, no haptic). Under Reduce Motion the layer rests at full size and only crossfades (`micro`); the tick is not drawn, just there. `DSCheckmarkShape` is internal.

---

## DSRating  ✅ 🧪 (colors)

`Components/DSRating.swift`.

**Accessibility:** Label "Rating", value "N out of M stars", adjustable (swipe up/down) when editable. Not a button. Override with `.accessibilityLabel(...)`.

```swift
DSRating(rating: Binding<Double>, count: Int = 5, step: Double = 1,   // 0.5 for half stars
         symbol: "star.fill", emptySymbol: "star", size: 28, spacing: DSSpacing.xs,
         tint: Color? = nil, emptyColor: Color? = nil, haptics: Bool = true)
DSRating(value: Double, count:, symbol:, emptySymbol:, size: 20, spacing: DSSpacing.xxs, tint:, emptyColor:)  // read-only, fractional fills
```

Drag-to-rate with `.selection` tick per star and `.light` on release; active star pops 1.22× with `springBouncy`. `tint` defaults to `palette.warning`, `emptyColor` to `palette.border`. Adjustable action when editable; the read-only init exposes the same label and value but its adjust action does nothing.

---

## DSPageControl  ✅ 🧪 (colors)

`Components/DSPageControl.swift`.

**Accessibility:** One element: label "Page", value "N of M" (1-based, clamped); adjustable (swipe up/down, stops at the ends) only when `allowsTap` is true. Hidden when there are no pages. Override with `.accessibilityLabel(...)`.

```swift
DSPageControl(currentPage: Binding<Int>, numberOfPages: Int,
              activeColor: Color? = nil, inactiveColor: Color? = nil,
              dotSize: DSSpacing.xs, activeWidth: DSSpacing.xl, spacing: DSSpacing.xs,
              allowsTap: Bool = true)
```

Active dot expands into a capsule with `springSmooth` (in place under Reduce Motion); tapping a dot fires `.selection`. The touch area is a 44 pt row with no gaps, mapped to the nearest dot (`DSPageControlLogic`); the layout keeps the dot height. A negative `numberOfPages` draws nothing. Defaults: `accent` / `palette.border`.

---

## Progress  ✅ 🧪 (colors)

`Animation/DSProgressAnimation.swift`.

```swift
DSCircularProgress(progress:, lineWidth: 6, size: 80, primaryColor: Color? = nil, trackColor: Color? = nil)
DSLinearProgress(progress:, height: 6, primaryColor:, trackColor:)
DSGradientProgress(progress:, height: 8, colors: [Color]? = nil, trackColor:)   // colors default to a single accent stop (solid)
DSStepProgress(currentStep:, totalSteps:, activeColor:, inactiveColor:)
DSAnimatedNumber(value:, format: "%.0f", style: .displayLarge)
```

Ring and bars start at 0 and animate with `DSAnimation.progress` on appear and on change; `DSStepProgress` draws `currentStep` segments at once and staggers color changes; the number uses `.counting` + `numericText` content transition.

Modifiers: `.dsShimmer()` (skeletons — width-independent, respects Reduce Motion), `.dsPulse()` (deprecated — use `.dsBreathe(_:)` instead).

---

## DSActivityRings  ✅

`Components/DSActivityRings.swift`. Concentric goal rings — the Apple Fitness "close your rings" pattern on Velvet tokens. One ring is `DSCircularProgress`; the value here is the *set*.

```swift
DSRing(progress: Double, color: Color? = nil, label: String? = nil)   // color nil → theme.accent

DSActivityRings(_ rings: [DSRing],
                size: CGFloat = 160, lineWidth: CGFloat = 14, spacing: CGFloat = DSSpacing.xxs,
                spring: Animation = DSAnimation.springSmooth,
                haptic: DSHapticStyle? = .success, accessibilityLabel: String = "Activity rings") { center }   // center optional
```

Rings draw outermost first, each one lane (`lineWidth + spacing`) inside the one outside it, and the whole set lives inside `size` (the arcs are inset by half the stroke). A ring that would leave no hole is not drawn. Geometry is the `DSCircularProgress` recipe (`Circle().trim(…)`, round cap, rotated −90°), so there is no arc trigonometry. Each ring fills with `spring` on appear (from empty) and on change; the track is `palette.border`, matching the progress family. **Closing:** when `progress` crosses 1 while the ring is on screen it lights up with a `.glow` of its own colour and fires `haptic`, both when the spring lands and only if the ring is still closed by then; rings closing together share one haptic (`DSRingMath.beatWindow`). A ring that appears closed glows but never buzzes. **Past the goal:** `progress` above 1 is clamped to a full ring (no wrap), VoiceOver still says the real percentage; negative and NaN count as 0. The optional trailing closure nests content inside the innermost ring; a no-centre convenience init exists (`Center == EmptyView`). Reduce Motion: rings jump to their value, the glow and haptic still mark a close. VoiceOver: one element (label + "Move 82 percent. Exercise 60 percent…" value), centre content stays separately reachable.

---

## DSSlideToConfirm  ✅

`Components/DSSlideToConfirm.swift`. Slide-to-confirm gate for irreversible actions, including payments.

**Accessibility:** Button with the label, hint "Double-tap to confirm", and a value: empty at rest, "Processing" while `onConfirm` runs, the `confirmedLabel` once confirmed. Activation is ignored while processing/confirmed.

```swift
DSSlideToConfirm(_ label: String, icon: String = "chevron.right", confirmedLabel: String = "Confirmed", accent: Color? = nil, finish: DSSlideFinish = .settle, onConfirm: @escaping () async throws -> Void)

enum DSSlideFinish { case settle, morphAndVanish }
```

A glass pill track with a knob filled by `accent ?? theme.accent`. The knob is a circle as tall as the track — it nests into the pill's rounded ends (no track surface above or below it) and starts flush with the leading edge; it's layered over the track's glass clip so its shadow isn't cropped. As the knob tracks the drag, an accent trail reveals behind it and the label dissolves letter by letter (paced by the drag — each letter waits its turn). The moment the confirmation commits, the label clears on a fast fade regardless of how far the letter-by-letter dissolve had got, so a quick flick past the threshold never leaves text hanging over the pill as it collapses. Tracking is pure 1:1 — no rubber-banding, no magnetic snap: physics tricks under a payment gesture read as the control second-guessing the user.

Threshold is 0.75 of available travel. The drag itself carries a detent texture — 8 `.soft` ticks across the full travel with intensity ramped 0.2 → 0.6 — and crossing the threshold fires `.rigid` once per drag. Releasing below it snaps the knob back with `springBouncy` and a `.light` haptic.

`onConfirm` is `async throws`, so one closure carries both a payment's latency and its outcome. The control spins while awaiting it, with a 500ms floor so a fast closure never flashes the spinner for a single frame; the floor is applied *after* the closure returns, so a slow charge is never padded. Success fires `.success`. A thrown error is a refusal: `.error` fires, the control re-opens and the knob returns to the start for a retry. The control never words its own failure — saying *why* is the parent's job. Existing synchronous call sites still compile unchanged, because `() -> Void` is a subtype of `() async throws -> Void`.

A cloud of small motes is emitted around the knob — around the finger — from the first touch until the outcome lands, brightening with drag speed. **Their tint is the status channel:** neutral (`palette.textTertiary`) throughout, sweeping to `palette.success` on success and staying neutral on refusal. They keep being emitted through the spinner on purpose: a mote lives under a second, so a cloud that stopped at the end of the drag would already be dead by the time there was anything to turn green.

`finish` decides what happens once the action resolves. `.settle` (default, the original behaviour) rests in place showing the check and `confirmedLabel` — right for a destructive confirmation, where the screen does not change so the control has to be the record that something happened. `.morphAndVanish` collapses the pill into a circle, resolves there, then dissolves while the motes disperse outward. It leaves its 56pt slot behind rather than collapsing it, so the parent's layout does not jump on the exact frame of the payoff; the parent cross-fades its own success state in place, or wraps the control in an `if` to collapse it. There is no reset API — re-mount with `.id(attempt)` to run it again.

Under Reduce Motion the knob and trail still move, but the per-letter label stagger collapses to one fade. Reduce Motion or Reduce Transparency suppresses the motes entirely. VoiceOver gets an `.accessibilityAction` so confirming never requires a drag.

---

## DSHoldToConfirm  ✅

`Components/DSHoldToConfirm.swift`. Press-and-hold confirmation, the companion to `DSSlideToConfirm`: a slide gates an action behind a deliberate *gesture*, a hold behind deliberate *time*. It shares the slide's vocabulary on purpose.

```swift
DSHoldToConfirm(_ label: String, icon: String? = nil, confirmedLabel: String = "Confirmed", duration: Double = 1.2, accent: Color? = nil, isFullWidth: Bool = true, surge: DSSurgeCurve? = nil, onConfirm: @escaping () async throws -> Void)
```

A glass pill (`glassThin`, `DSRadius.chip`). While a finger is down a ring in `accent ?? theme.accent` charges around it over `duration`, a `trim` of the pill's capsule, so at rest it draws nothing (no border). When it closes the pill fills with the accent, a spinner shows while `onConfirm` runs (500ms floor, applied after the closure returns, as in the slide), then `.success`, a check and `confirmedLabel`. A throw is a refusal: `.error`, a 220ms beat, and the control re-opens. No reset API; re-mount with `.id`. Lifting early cancels: `.light` and the ring springs back, `onConfirm` never runs.

The charge clock is a cancellable `Task` (`chargeSchedule`: six equal steps summing to `duration`), not the ring animation, so a lift can never leak a confirm. The action itself runs in a separate task so a disappearing view cancels the hold but never a payment already in flight. A `.soft` detent fires on touch-down and at each step, ramped 0.2 to 0.6 like the slide's; the press dips with `DSPress.scale`. All labels are stacked in a `ZStack` so the pill doesn't resize between states. Filled label color follows the accent roles: `onAccent` on the theme accent, `textOnPrimary` on a status color. The ring is essential feedback, so Reduce Motion keeps it and only swaps the bounces for `DSAnimation.fast`. VoiceOver gets the slide's hint and value words and a plain activation (`accessibilityAction`) that confirms without holding. `.disabled(true)` dims to 0.5.

Pick a slide when the risk is an accidental touch (a payment, a destructive button a thumb could brush); pick a hold when the risk is sustained intent (power off, hold-to-record) or when one hand is all the user has.

`surge:` (beta) turns the charge into a [surge](#dssurge--beta): the six detents give way to one deep Core Haptics hum whose intensity follows the curve as the ring fills, light gathers around the pill, closing the ring pops, and an early release sinks hum, light and ring back together on the `springGentle` constants (no `.light` tap — the falling hum is the feedback). The surge driver then owns the charge: ring, completion and haptic read its one progress value instead of the `Task` schedule; backgrounding mid-hold releases. Everything after the ring closes (spinner, refusal, retry) is unchanged, and a refusal eases the ring back to empty.

---

## DSThinkingIndicator  ✅

`Components/DSThinkingIndicator.swift`. Ambient indicator for AI and background processing states.

```swift
DSThinkingIndicator(phrases: [String] = ["Thinking", "Weighing options", "Almost there"], symbol: String = "sparkles", interval: TimeInterval = 2.6, tint: Color? = nil)
```

A symbol carries layered `.breathe.byLayer` and `.variableColor.iterative` effects; phrases cycle on a `TimelineView(.periodic)` schedule and assemble letter by letter with `DSAnimation.stagger(index:)`. No haptics — it is a status indicator, not an interaction. Under Reduce Motion the symbol effects turn off and letters stop staggering, but phrases keep cycling as a cross-fade because the phrase is information rather than decoration. Layout reserves width for the widest phrase so nothing reflows.

---

## DSTypewriterText  ✅

`Components/DSTypewriterText.swift`. Character-by-character typing animation with caret and phrase cycling.

```swift
DSTypewriterText(_ phrases: [String], style: DSTextStyle = .title1, typingSpeed: TimeInterval = 0.06, erasingSpeed: TimeInterval = 0.03, holdDuration: TimeInterval = 1.4, loops: Bool = true, caretColor: Color? = nil)
```

Types a phrase out character by character, holds it, erases it, then moves to the next. Works on any `[String]`; steps by `Character` so emoji and accents are never split. Driven by a cancellable `Task`, not a `Timer` — cancelled on disappear and restarted when `phrases` or Reduce Motion changes. `loops: false` stops on the last phrase fully typed. A blinking caret in `caretColor ?? theme.accent` runs throughout. Under Reduce Motion there is no typing or erasing and the caret is static (not hidden), but phrases still cycle in full. VoiceOver always announces the whole phrase, never the half-typed fragment. Layout reserves width for the widest phrase — keep phrases short enough to fit on one line.

---

## DSExpandableText  ✅

`Components/DSExpandableText.swift`. Clamp-and-reveal for long copy.

```swift
DSExpandableText(_ text: String, lineLimit: Int = 3, expandLabel: String = "Show more", collapseLabel: String = "Show less", style: DSTextStyle = .body, color: Color? = nil, haptic: DSHapticStyle = .light)
```

Collapses `text` to `lineLimit` lines and springs open on tap. Truncation is measured, not guessed: two hidden copies of the text (one clamped to `lineLimit`, one unbounded) sit in the copy's `.background` and report their height with `onGeometryChange` (iOS 18 / macOS 15); the toggle shows only when the unbounded copy is taller by more than half a point, so short copy has no affordance. Neither probe depends on the expanded state, so the toggle never flickers. The rules (`lines(for:)`, `isTruncated`, `revealHeight`) live in an internal `DSExpandableTextLayout` and are unit tested.

The reveal animates a frame, not `lineLimit`: the visible `Text` is `fixedSize(vertical:)`, then `frame(height: revealHeight, alignment: .top)` and `.clipped()`, with `revealHeight` switching between the two measured heights under `DSAnimation.springSmooth`. Animating `lineLimit` directly re-wraps the text on the first frame and centres it in a frame that is still resizing, so lines jump. Two states keep it clean: `isExpanded` is the target (frame, chevron, label), `showsFullCopy` lays the text out without a limit and is set before an expand and cleared in the `withAnimation` completion of a collapse, so the ellipsis only changes while it is clipped away. Chevron rotates 180°, label crossfades (`.contentTransition(.opacity)`), the haptic fires on the tap. Copy color is `color ?? palette.textPrimary` via `.ds(_:)`, so it scales with Dynamic Type and re-measures; the toggle uses `theme.ink`. Reduce Motion skips the animation and sets both states directly. VoiceOver reads the full copy whether collapsed or expanded; the toggle is a button labelled with its visible text with the value Collapsed or Expanded, the chevron and the probes are hidden.

Known gaps: the expansion state is internal (no `isExpanded` binding), so a list cannot expand or collapse rows for you or remember it across reloads; the label strings are English defaults you pass in to localize.

---

## DSStepper  ✅

`Components/DSStepper.swift`. Numeric −/value/+ stepper on a glass track.

```swift
DSStepper(value: Binding<Int>, in range: ClosedRange<Int> = 0...99, step: Int = 1, accent: Color? = nil)   // accent tints the − and + glyphs; defaults to theme.ink
```

Tapping either glyph steps the bound value, clamped into `range`. The number rolls with `.numericText`. Each successful step fires `.selection` haptic; at a bound the value does not move, the whole track fires one `.dsJiggle` refusal wiggle plus a `.warning` haptic. The buttons deliberately stay hit-testable at a bound (never `.disabled`) so refusal can actually be felt — they just dim. Stepping clamps into `range`, so a `step` that does not evenly divide the range lands on the bound instead of overshooting; a non-positive `step` is treated as `1`. Exposes `.accessibilityAdjustableAction` so VoiceOver gets native increment/decrement.

---

## DSAudioBars  ✅

`Components/DSAudioBars.swift`. Ambient audio-level visualiser — a row of capsule bars that ripple like a graphic equaliser while active and ease down to a flat resting line when idle. The audio sibling of `DSThinkingIndicator`: reach for it on voice/dictation, recording and call UIs, now-playing rows, "listening" states and AI voice.

```swift
DSAudioBars(isActive: Bool = true,
            level: Double? = nil,       // live level 0...1 = ripple amplitude; nil = full amplitude
            barCount: Int = 5,
            barWidth: CGFloat = DSSpacing.xxs,
            spacing: CGFloat = DSSpacing.xxs,
            height: CGFloat = DSSpacing.xl,
            color: Color? = nil)       // defaults to theme.accent
```

Motion: bar heights are computed analytically from one `TimelineView(.animation)` clock (the `DSParticleField` approach), not N `repeatForever` springs: two summed sines per bar with a per-bar phase offset. The row is an `Animatable` view whose `intensity` (isActive) and `amplitude` (level) are interpolated, so it eases between idle and live (`DSAnimation.normal`) and between levels (`DSAnimation.fast`) without a branch in the view tree. Eased curves, not springs: this is ambience. **CPU:** the timeline is paused unless active, visible (`onAppear`/`onDisappear`), the scene is active and Reduce Motion is off (`DSAudioBarsMath.isTicking`). Reduce Motion: a resting state — idle is a flat line, active freezes on a symmetric bell, and `level` is ignored.
Theming: fill is `color ?? theme.accent`; sizes come from `DSSpacing` tokens.
Accessibility: decorative, `accessibilityHidden(true)` — pair with a visible label (e.g. "Listening…"). No haptics: there is no interaction.
## DSWaveform  ✅

`Components/DSWaveform.swift`.

```swift
DSWaveform(_ samples: [Double], progress: Binding<Double>, duration: TimeInterval? = nil, accent: Color? = nil, accessibilityLabel: String = "Waveform", onSeek: ((Double) -> Void)? = nil)
```

The scrubber of a voice message, podcast or recording: one bar per 6 pt (4 pt wide), each the loudest sample in its share of `samples` relative to the loudest overall, centred vertically, a dot at silence. Painted in a `Canvas` twice, the rest tone (`textTertiary`) and then the accent clipped at the playhead, so the fill edge is smooth mid-bar. The row is a private `Animatable` view driven by fill, entrance growth and loupe swell. A `DragGesture(minimumDistance: 0)` jumps on touch and scrubs; while the finger is down the binding follows it, outside writes are ignored, a 2 pt accent playhead shows and bars within 40 pt swell up to 30% (`DSAnimation.interactive`); on lift (or cancel) `onSeek` runs once. Haptics: `.selection` on catching the playhead, `.rigid` on arriving at an end. The rules are internal and unit-tested: `DSWaveformLogic` (`barCount`, `levels(from:count:)`, `barHeight`, `swell(distance:radius:)`, `progress(atX:width:)`, `accessibilityValue(progress:duration:)`, `timeString`, `adjusted(_:direction:duration:)`) and `DSWaveformFeedback`. Always left to right. Reduce Motion: no entrance growth, no loupe. VoiceOver: one adjustable element, "0:21 of 0:42" with a duration (steps of a tenth of the clip in whole seconds, 1–5 s), a percentage without (5% steps).

---

## DSSignaturePad  ✅

`Components/DSSignaturePad.swift`.

```swift
DSSignaturePad(signature: Binding<DSSignature>, placeholder: String = "Sign here", color: Color? = nil, accessibilityLabel: String = "Signature")
```

A pad to sign with a finger (deliveries, rentals, consent and waiver forms). The pad is a `theme.subtleFill` wash with `dsWashEdge` at `DSRadius.surface`, at least 160 pt tall, with a signing line and an "×" and a placeholder that fades once ink starts. A `DragGesture(minimumDistance: 0)` feeds `DSSignaturePen`. Samples closer than 1 pt are dropped, points are clamped to the pad, and each width eases 30% toward a speed target (5 pt at rest, 1.5 pt at 1,200 pt/s). The stroke in progress stays in view state and joins the binding on lift or cancel. Strokes are drawn in a `Canvas` as quadratic curves from midpoint to midpoint (`DSSignatureLogic.segments(of:)`), one path per quarter-point width bucket, and a single point becomes a dot. `DSSignature` (public, `Equatable`/`Sendable`/`Codable`) exposes `strokes`, `isEmpty`, `inkLength`, `bounds`, `clear()`, `undo()` and `cgImage(color:scale:)` (an `ImageRenderer` crop of the ink plus 8 pt, transparent). A Clear `DSIconButton` springs in while there is ink, and cleared ink fades on `DSAnimation.fast`. Haptics: `.soft` when ink first touches an empty pad. Always left to right. Reduce Motion: no fade, no spring. VoiceOver: one element, "Empty" / "Signed", with a Clear action; on iOS `accessibilityDirectTouch(options: .requiresActivation)`.

---

## DSCompareSlider  ✅

`Components/DSCompareSlider.swift`.

```swift
DSCompareSlider(position: Binding<Double>, beforeLabel: String? = "Before", afterLabel: String? = "After", accessibilityLabel: String = "Comparison", @ViewBuilder before: () -> Before, @ViewBuilder after: () -> After)
```

Two versions of the same view split by a handle: `after` fills the slider, `before` sits on top masked to a leading rectangle `position` wide, so both keep their own layout and only the cut moves. Clipped to `DSRadius.surface`. The handle is a 2 pt `textOnPrimary` line and a 40 pt knob with accent arrows, on `dsShadow`; the knob lifts 12% on `springSnappy` while held. `onTapGesture(coordinateSpace:)` springs the handle to a tap; a `simultaneousGesture` `DragGesture(minimumDistance: DSSpacing.xs)` follows the finger (`DSAnimation.interactive`) once the first movement is judged sideways, and leaves a vertical drag to the scroll view. Glass side labels (`.glassThin`, `.ds(.caption1)`) fade out as their side narrows from 24% to 12%. Haptics: `.selection` on catch and on reaching or crossing the middle, `.rigid` on arriving at an end. Geometry is always left to right; the content keeps its own layout direction. The rules are internal and unit-tested: `DSCompareSliderLogic` (`clamped`, `position(atX:width:)`, `isHorizontal`, `share(of:at:)`, `labelOpacity(_:at:)`, `crossesMiddle(from:to:)`, `accessibilityValue(position:beforeLabel:afterLabel:)`, `adjusted(_:direction:)`) and `DSCompareSliderFeedback`. Reduce Motion: no springs, no lift. VoiceOver: one adjustable element, "Before 60 percent, After 40 percent", a tenth per swipe.

---

## DSSlider  ✅

`Components/DSSlider.swift`. Continuous value control — the input Stepper/Rating/Toggle (all discrete) left uncovered.

```swift
DSSlider(value: Binding<Double>, in bounds: ClosedRange<Double> = 0...1, step: Double? = nil, accent: Color? = nil, haptics: Bool = true)
```

A slim track, an accent fill that trails to the knob's centre, and a white knob (`palette.textOnPrimary`, like DSToggle) that lifts `1.12×` and grows a diffuse accent halo (the focus-glow recipe) while grabbed. The track is `theme.subtleFill` on a `dsBackdrop()` screen and `palette.border` (DSToggle's off track) on a plain one, where `subtleFill` is near-white and the 8pt line would vanish. The knob follows the finger and a tap anywhere jumps to that spot (`minimumDistance: 0`); the touch travel is inset by the knob radius at each end so finger and knob centre agree.

The value mapping is `DSSliderScale` (internal, unit-tested): `clamped` (NaN falls to the lower bound), `snapped` (notches at `lower + k × step`, plus the upper bound even when `step` doesn't divide the span, so the far end is always reachable, like DSStepper), `fraction`/`value(atFraction:)`, `value(atX:trackWidth:knobDiameter:)` (nil until the track is measured) and `adjusted` (VoiceOver: the next notch, or a tenth of the span). A non-positive `step` is continuous. The bound value is clamped and written back on appear and whenever it changes, so it never stays outside `in`.

Haptics: a continuous slider is silent between the ends and fires one `.rigid` detent on *arriving* at either bound; a stepped one also fires `.selection` per notch crossed. Touching down on the notch or end the knob already rests on is silent (the feedback state is seeded from the current value at touch-down). `haptics: false` silences both. Reduce Motion pins the grab lift and drops the spring lag (the halo stays: it is opacity only). `.disabled(true)` dims to 0.5 and drops the gesture. Exposes `.accessibilityAdjustableAction` and a value ("60 percent" for the default `0...1`, otherwise the number, with only the decimals `step` needs). Show your own visible read-out alongside it, the way `DSRating`'s call sites do.

---

## Motion primitives  ✅

`Animation/DSMotion.swift`. Ambient effects for decorative swell, attention-holding jiggles, entrances, edge highlights, and hue shifts. The motion components adapt techniques (not code) from [amosgyamfi/open-swiftui-animations](https://github.com/amosgyamfi/open-swiftui-animations); each file names its upstream inspiration in a header comment.

```swift
func dsBreathe(_ intensity: DSBreatheIntensity = .medium) -> some View
func dsJiggle<T: Equatable>(trigger: T) -> some View
func dsPopIn(delay: Double = 0) -> some View
func dsEdgeSweep(radius: CGFloat = DSRadius.card, isActive: Bool = true) -> some View
func dsHueDrift(isActive: Bool = true) -> some View

DSMotion.loop(_ base: Animation, autoreverses: Bool = true, unless reduceMotion: Bool) -> Animation?
```

Reach for `.dsBreathe()` on any element that should read as "alive and waiting" (loading states, avatars, status indicators). Use `.dsPopIn()` for list entrances, `.dsJiggle(trigger:)` when an input is rejected or something needs shaking attention. `.dsEdgeSweep()` signals processing or recording (pair it with the surface radius). `.dsHueDrift()` is purely decorative — adds life to a solid fill without leaving the theme. All five settle to a resting state under Reduce Motion (breathe at scale 1, drift at 0°) instead of being skipped; `DSMotion.loop(_:unless:)` handles this by returning `nil`.

---

## DSTabBar  ✅

`Components/DSTabBar.swift`. Floating glass tab bar. Depends on `DSCountBadge`.

```swift
DSTabBar(selection: Binding<Value>, items: [DSTabItem<Value>],
         accent: Color? = nil,                    // selected capsule; nil = theme accent
         haptic: DSHapticStyle = .selection)
DSTabItem(_ title: String, value: Value, icon: String, selectedIcon: String? = nil, badge: Int? = nil)
```

Glass capsule (`.glass`, `DSRadius.chip`, `.lg` shadow). The selected tab sits on a solid accent capsule (`onAccent` content) that slides with `matchedGeometryEffect` on `springSnappy` (`fast` under Reduce Motion); the icon swaps to `selectedIcon` and bounces once. The haptic fires only when the selection changes. VoiceOver: tab-bar trait, one button per tab with `.isSelected`, badge read as "3 new". Place with `.safeAreaInset(edge: .bottom)`.

---

## DSSectionIndex  ✅

`Components/DSSectionIndex.swift`. No dependencies beyond the core.

```swift
DSSectionIndex(_ titles: [String], accent: Color? = nil, accessibilityLabel: String = "Section index", action: @escaping (String) -> Void)
```

A 44 pt-wide column of `caption2` titles (16 pt rows that scale with Dynamic Type) for the trailing edge of a long list. The first touch and each new title under the finger call `action` with that title and fire a `.selection` tick; the caller scrolls (`ScrollViewReader.scrollTo`, no animation). While the finger is down, a `.glassThin` track fades in, the letters within 2.5 rows of the finger fan toward the list (up to 20 pt, 1.5×, smoothstep falloff) on `DSAnimation.interactive`, the hovered title turns accent, and an accent bubble beside the finger shows it in `title1`. A finger above or below the column holds the first or last title. Too short for every title, the column collapses to an odd number of rows, title and dot alternating, first and last always shown; sliding over a dot walks through the titles it hides. The fan is trailing padding inside a fixed-width frame and the bubble is placed with alignment guides, so both follow the layout direction. The rules are internal and unit-tested: `DSSectionIndexLogic` (`entries`, `capacity`, `title(atY:)`, `row(ofTitle:)`, `fan`, `adjusted`, `accessibilityValue`) and `DSSectionIndexTracker` (a jump per new title). Reduce Motion: no fan or scale; the accent title and the bubble (a fade) remain. VoiceOver: one adjustable element, value the last title jumped to (the first before any jump); swipe up or down for the next or previous section.

---

## DSCarousel  ✅

`Components/DSCarousel.swift`.

```swift
DSCarousel(_ data: Data, currentPage: Binding<Int>,      // or omit currentPage for a self-managed index
           peek: CGFloat = DSSpacing.xxxl, spacing: CGFloat = DSSpacing.sm,
           haptic: DSHapticStyle? = .selection) { item in … }
```

`.viewAligned` scroll, `contentMargins` peek (`peek - spacing` of each neighbor shows), `containerRelativeFrame` items, `scrollTransition` depth from `DSCarouselMath.depth(for:)` (scale 0.9, opacity 0.6, 4° yaw at ±1, scaled toward the centre item so the peek survives). Identity under Reduce Motion. Haptic once per user-driven page change, not on programmatic ones. Items should fill the carousel's height (`.frame(maxHeight: .infinity)`): the scroll view clips.

---

## DSSheet  ✅

`Components/DSSheet.swift`. Styling wrapper over the native sheet.

```swift
.dsSheet(isPresented: Binding<Bool>, detents: Set<PresentationDetent> = [.medium, .large], onDismiss: (() -> Void)? = nil) { … }
.dsSheet(item: Binding<Item?>, detents:, onDismiss:) { item in … }
```

Detents + visible grabber. Background: `.regularMaterial` before iOS/macOS 26, the system Liquid Glass sheet from 26 on, solid `backgroundElevated` under Reduce Transparency. Re-injects the presenter's `DSTheme` and sets `dsOnBackdrop` to false inside. No haptic.

---

## DSDisclosureGroup  ✅

`Components/DSDisclosureGroup.swift`. Glass accordion / FAQ row — a custom, themed replacement for the stock `DisclosureGroup` (whose open/close animation breaks inside a `ForEach` on iOS 17, whose chevron ignores the tint, and which has no haptics or glass).

```swift
DSDisclosureGroup(_ title: String, subtitle: String? = nil, icon: String? = nil,
                  initiallyExpanded: Bool = false, haptic: DSHapticStyle = .light) { content }
DSDisclosureGroup(_ title: String, subtitle: String? = nil, icon: String? = nil,
                  isExpanded: Binding<Bool>, haptic: DSHapticStyle = .light) { content }
```

Two inits: self-contained (`initiallyExpanded:`) and controlled (`isExpanded:`, for "one open at a time"). On a `.glass` surface at `DSRadius.card`. The body sits in a private `Layout` (`DSDisclosureReveal`) whose `animatableData` is the revealed fraction, so the card grows with the body on `springSmooth`, the body fades with it and the chevron rotates 180° on the same spring; the body is laid out at full height and clipped, so text never re-wraps mid-reveal. The animation hangs off the open state (`.animation(_, value:)`), so it plays for a bound `isExpanded` flipped from outside and retargets on rapid taps. A hairline `palette.divider` splits header from body; the header dips with `DSPress.scale`. `.light` haptic on each toggle. The body stays mounted while collapsed (keeps its state), hidden from touch and VoiceOver. Reduce Motion: a short `DSAnimation.fast` ease instead of the spring, haptic still fires. Reduce Transparency: solid elevated surface. Header is one combined button with value Expanded/Collapsed and a "Shows/Hides the details" hint; the icon and chevron are `accessibilityHidden`.

---

## DSNumberTicker  ✅

`Components/DSNumberTicker.swift`.

```swift
DSNumberTicker(_ value: Double, format: some FormatStyle<Double, String>,
               style: DSTextStyle = .displayMedium, color: Color? = nil)
DSNumberTicker(_ value: Int, style: DSTextStyle = .displayMedium, color: Color? = nil)
```

Odometer digits: each digit is a 0–9 column in a private animatable `Layout` that rolls on `springSmooth`, staggered 0.03 s from the units digit. Slot ids count from the right (`slots(for:)`, tested), so 99 → 100 keeps its digits. The view is `fixedSize()`: it never compresses, because a squeezed static slot ("US$") would clip. Reduce Motion: crossfade. One accessibility element with the formatted string and `.updatesFrequently`. No haptics.

---

## DSTimeline  ✅

`Components/DSTimeline.swift`. Vertical progress timeline — the content-bearing, vertical complement to `DSStepProgress`.

```swift
DSTimeline(_ items: [DSTimelineItem], currentStep: Int,
           nodeSize: CGFloat = DSSpacing.xxl, lineWidth: CGFloat = DSSpacing.xxxs,
           accent: Color? = nil, haptics: Bool = true)

DSTimelineItem(_ title: String, subtitle: String? = nil, icon: String? = nil)
```

Steps are positional: identity is the enumerated index (`id: \.offset`), so rebuilding `items` keeps nodes animating in place. The rules live in an internal `DSTimelineProgress` (clamp, status, connector fill, `isAdvance`) so they are unit tested: `currentStep` clamps to `0...items.count`, steps before it are complete, the one at it is current, the rest upcoming. Each row is `HStack(alignment: .top)`: node, then a content column whose title is `frame(minHeight: nodeSize)` so it centres on the node at any text size (`nodeSize` is a `@ScaledMetric` relative to `.callout`). The connector is a track capsule with an accent capsule on top at `scaleEffect(y:)` anchored at the top, clipped to the track, and drawn as the row's `.background` offset below the node — not as a flexible child of the rail. The live node's glow sits on its own `dsBreathe(.medium)` layer behind the node and is inserted only while the step is current. The spring (`springSmooth`, or `fast` under Reduce Motion) and the single `.success` haptic are keyed on the clamped step through `animation(value:)` and `onChange` (no `initial:`), and the haptic additionally requires `isAdvance`. One accessibility element per step: title and subtitle as label, status as value.

Known gaps: vertical only; no branching; a jump of several steps fills all connectors at once rather than in sequence.

---

## Charts: DSSparkline / DSBarChart  ✅

`Components/DSCharts.swift`. No Swift Charts dependency.

```swift
DSSparkline(_ values: [Double], color: Color? = nil, lineWidth: CGFloat = 2,
            showsFill: Bool = true, showsLastPoint: Bool = true, accessibilityLabel: String = "Trend")
DSBarChart(_ values: [Double], labels: [String]? = nil, selection: Binding<Int?>? = nil,
           color: Color? = nil, accessibilityLabel: String = "Chart")
```

Sparkline: monotone cubic (Fritsch–Carlson) so the curve never overshoots the data, draw-on with `trim`, morph between same-count datasets through an animatable series, breathing last point. Bar chart: staggered spring growth, negative values clamp to 0, tap or drag to scrub with a `.selection` haptic per bar, bars dim only while one is selected. Both provide `AXChartDescriptorRepresentable` (VoiceOver Audio Graphs) and a spoken summary. Reduce Motion: data appears at rest.

---

## DSSkeleton  ✅

`Components/DSSkeleton.swift`.

```swift
DSSkeleton(width: CGFloat? = nil, height: CGFloat = DSSpacing.sm, cornerRadius: CGFloat = DSRadius.xs)
DSSkeleton.circle(_ diameter: CGFloat)
.dsSkeleton(_ isLoading: Bool)
```

Blocks: `washSurface` on a backdrop, `palette.border` elsewhere, with `dsShimmer`; hidden from VoiceOver. The modifier redacts the real view (`.redacted(reason: .placeholder)`), pulses its opacity from a `TimelineView` (1 → 0.5 → 1 over 3.6 s; paused when not loading or under Reduce Motion), disables hit testing and reads "Loading". It never branches on `isLoading` and never duplicates content, so `@State` and `.task` inside survive the toggle. A `repeatForever` animation was avoided on purpose: it can keep running after loading ends.

---

## DSSuccessCheck  ✅

`Components/DSSuccessCheck.swift`.

```swift
DSSuccessCheck(isComplete: Bool, size: CGFloat = 64, color: Color? = nil,
               haptic: DSHapticStyle? = .success, accessibilityLabel: String = "Done")
```

Ring strokes, disc fills, check draws (eased state), then one pop and a fading halo on a `keyframeAnimator` track (`SpringKeyframe` matching `springBouncy`). The haptic and the VoiceOver announcement land at the pop peak (0.65 s of 0.9 s). Fill is `palette.success`, check `palette.textOnPrimary`. Resets quietly; Reduce Motion crossfades the finished seal in.

---

## DSLikeButton  ✅

`Components/DSLikeButton.swift`.

```swift
DSLikeButton(isLiked: Binding<Bool>, count: Int? = nil, size: CGFloat = DSSpacing.xl,
             symbol: String = "heart.fill", emptySymbol: String = "heart",
             tint: Color? = nil, haptic: DSHapticStyle = .soft,
             accessibilityLabel: String = "Like")
```

Favorite / like / bookmark toggle. Liking swaps the symbol with `contentTransition(.symbolEffect(.replace))`, pops the glyph on a `keyframeAnimator` track (`SpringKeyframe` matching `springBouncy`) and radiates one filled halo in the tint, the same halo mechanism as `DSSuccessCheck`, so there's no border. The haptic fires on the peak of the pop (0.13 s after the tap); unliking is quiet (no pop, no halo, haptic on the tap), and rapid taps restart the one track instead of stacking. The beat belongs to the tap: setting `isLiked` from code swaps the symbol without a pop or a haptic. An optional `count` rolls with `.numericText`. Tap target is at least 44 pt, press dips with `DSPress.iconScale`, disabled dims. Reduce Motion: no pop or halo, crossfades instead of morphs, haptic on the tap. Tint defaults to `theme.accent`, the rest color to `palette.textSecondary`. VoiceOver: toggle button, value "Liked, 129" / "Not liked".

---

## DSReactionBar  ✅

`Components/DSReactionBar.swift`. No dependencies beyond the core.

```swift
DSReactionBar(selection: Binding<String?>, reactions: [String] = DSReactionBar.defaultReactions, accent: Color? = nil, accessibilityLabel: String = "Reaction")
```

A glass capsule of emoji (default 👍 ❤️ 😂 😮 😢 🙏) in 44 pt cells that scale with Dynamic Type. Press and slide: the emoji under the finger grows to 1.6× and rises, its neighbours less (a dock-style falloff over 1.75 cells), on `DSAnimation.interactive`; a `.selection` tick lands on each new emoji (not on the first touch). Letting go picks it (`.soft`), it jumps and falls back on a `keyframeAnimator` track, and an accent dot springs under it; picking it again clears the binding (`.light`, no jump). A finger more than 1.5 cells from the bar hovers nothing, so letting go there, or a cancelled touch, changes nothing. The rules are internal and unit-tested: `DSReactionBarLogic` (`index(at:)`, `scale(at:fingerX:)`, `lift`, `picked`, `adjusted`, `haptic`, `jumps`, `accessibilityValue`) and `DSReactionBarTracker` (hover and tick per drag). The beat belongs to the gesture: setting `selection` from code moves the dot quietly. Reduce Motion: no swell or jump, a flat wash marks the hovered emoji. VoiceOver: one adjustable element, value the emoji or "None"; down from the first reaction clears it.

---

## DSCircularSlider  ✅

`Components/DSCircularSlider.swift`. Depends on `DSSlider.swift` (`DSSliderScale`).

```swift
DSCircularSlider(value: Binding<Double>, in bounds: ClosedRange<Double> = 0...1, step: Double? = nil, accent: Color? = nil, accessibilityLabel: String = "Dial", @ViewBuilder content: () -> Content)
```

A 270° arc open at the bottom (start 135°, clockwise over the top), DSSlider's track, fill and knob bent into a ring, your content in the middle; an overload without `content` draws a bare dial. The rules are internal and unit-tested: `DSCircularSliderLogic` (`angle(ofFraction:)`, `angle(of:center:)`, and `fraction(atAngle:previous:)`, which holds at the end the drag came from in the gap and refuses a jump of more than half the arc) and `DSCircularSliderTracker` (a drag must start at least half the radius out, so the content never moves the value; once tracking, the centre fifth is ignored). `DSCircularSliderFeedback` gives DSSlider's beat: `.rigid` on arriving at an end, `.selection` per new notch. Fill and knob move by `trim` and `rotationEffect`, so a spring carries the knob along the arc, not across the chord. The ring is drawn left-to-right in every layout direction. VoiceOver: one adjustable element.

---

## DSRulerPicker  ✅

`Components/DSRulerPicker.swift`. Depends on `DSSlider.swift` (`DSSliderScale`).

```swift
DSRulerPicker(value: Binding<Double>, in bounds: ClosedRange<Double>, step: Double = 1, accent: Color? = nil, accessibilityLabel: String = "Ruler")
```

A tape of ticks (10 pt apart; short, half-height every 5, tall and labelled every 10, counted from zero) that slides under a fixed accent needle, both edges faded by a gradient mask. The tape is a `Canvas` in a private `Animatable` view driven by one value, the value under the needle, so a settle is one spring and only the ticks on screen are drawn. A drag follows the finger 1:1 (left brings higher values); the release projects `predictedEndTranslation` (unless the finger rested for `flickWindow`, 0.08 s, before lifting), snaps, and springs there (`springSmooth`, `DSAnimation.fast` under Reduce Motion). The rules are internal and unit-tested: `DSRulerPickerLogic` (`value(from:translation:)`, `restingValue(from:translation:predictedTranslation:restBeforeLift:)`, `offset(of:display:)`, `ticks(display:halfWidth:)`, `kind(ofNotch:)`, `label(for:)`) on top of `DSSliderScale`, and `DSRulerPickerFeedback` (`.selection` per new notch, `.rigid` on arriving at an end). Always left to right. VoiceOver: one adjustable element, one notch per swipe.

---

## DSRangeSlider  ✅

`Components/DSRangeSlider.swift`. Depends on `DSSlider.swift` (`DSSliderScale`).

```swift
DSRangeSlider(range: Binding<ClosedRange<Double>>, in bounds: ClosedRange<Double> = 0...1, step: Double? = nil, minimumDistance: Double = 0, accent: Color? = nil)
```

Two knobs on DSSlider's track, the accent fill between them. The rules are `DSRangeSliderLogic` (internal, unit-tested): `normalized` (clamp, snap, then widen to `minimumDistance`, upward if there is room, otherwise pinned to the top), `limits(for:in:)` (a knob travels from its end of the track to the notch `minimumDistance` from the other knob), `moving`, `adjusted` (VoiceOver: one notch, stopped the same way), `isAtLimit`, `value(atX:…)` (unsnapped, same knob inset as DSSlider) and `thumb(nearest:in:)` (the nearer knob; on stacked knobs the side of the touch, and the lower knob at the top of the track). `DSRangeSliderFeedback` decides the haptic per move: `.rigid` on arriving at a limit, `.selection` per new notch on a stepped slider, never both. The knob is picked on touch-down and kept until the drag ends. Knobs are placed by leading padding rather than `offset`, so their accessibility frames match the drawing. VoiceOver: a container with two adjustable elements, "Minimum" and "Maximum".

---

## DSKeypad  ✅

`Components/DSKeypad.swift`.

```swift
DSKeypad(text: Binding<String>, maxLength: Int? = nil, decimalPlaces: Int = 0, haptic: DSHapticStyle = .light)
```

On-screen numeric keypad (1–9, separator, 0, delete on a 3 × 4 `Grid`) for amounts, passcodes and quantities. Edits a `String`, because "12." and "0.50" are valid in-progress amounts. The rules are `DSKeypadLogic.apply` (internal, unit-tested): `maxLength` counts digits only (`nil` or < 1 is unlimited); `decimalPlaces: 0` hides the separator key and keeps leading zeros (PINs); above 0 a lone leading "0" is replaced by the next digit, "00" is refused, a separator typed first becomes "0.", one separator at most, and at most `decimalPlaces` digits after it; delete drops the last character and is refused on empty. The separator follows `\.locale`. Digit keys sit on `theme.subtleFill` at `DSRadius.control`, 64 pt tall; separator and delete are bare glyphs. Every key dips with `DSPress.scale` plus a faint ink wash. Accepted keys fire `haptic`; refused keys fire `.warning` and `dsJiggle` that key (rests under Reduce Motion). VoiceOver: a "Keypad" container of buttons with the keyboard-key trait ("7", "Decimal point", "Delete"); the app's read-out carries the value.

---

## DSTagField  ✅

`Components/DSTagField.swift`. Depends on `DSFlowLayout.swift` and `DSMotion.swift` (`dsJiggle`).

```swift
DSTagField(tags: Binding<[String]>, placeholder: String = "Add a tag", maxTags: Int? = nil, accent: Color? = nil, haptic: DSHapticStyle = .light)
```

A text field that turns typed words into accent pills inside it (skills, invitees, labels, keywords). The rules are `DSTagFieldLogic` (internal, unit-tested): `normalized` (trim, collapse whitespace runs), `add` (blank → ignored; a case-insensitive duplicate → refused with the existing index; past `maxTags` → refused; `nil` or < 1 is unlimited), `split` / `ingest` (Return, `,`, `;` or a newline end a tag; a paste commits every piece in order; a piece that doesn't fit a full field stays in the draft), `backspace` (hardware Delete on an empty draft arms the last pill, the second Delete removes it) and `announcement`. Pills sit in a `DSFlowLayout` with the draft `TextField` (min width 128) on a `theme.subtleFill` well at `DSRadius.control` with `dsFocusGlow`. Adds fire `haptic` once per commit; refusals fire `.warning` once and `dsJiggle` the duplicate pill or the draft; removal fires `.selection`. Pills are buttons read as "Remove <tag>"; changes are announced. Leaving the field commits the draft.

---

## DSDayStrip  ✅

`Components/DSDayStrip.swift`. No dependencies beyond the core.

```swift
DSDayStrip(selection: Binding<Date>, in bounds: ClosedRange<Date>, accent: Color? = nil, haptic: DSHapticStyle = .selection, accessibilityLabel: String = "Date")
```

A horizontal strip of days (short weekday over the number) in a `ScrollView` + `LazyHStack` with `.viewAligned` snapping. The selected day sits in an accent `Capsule` that slides between cells with `matchedGeometryEffect` on `springSnappy`; the strip `scrollTo`s it, centred, on appear and on every change. Today carries a 4 pt dot and its number in `theme.ink`. The rules are `DSDayStripLogic` (internal, unit-tested): `days` (every day from the lower bound's day to the upper bound's, each at `startOfDay`, DST-safe, capped at 3,660), `clamp`, `contains`, `step` (one day, `nil` past either end) and `accessibilityValue` ("Friday, November 13", plus ", Today"). A tap writes the start of the tapped day and fires `haptic`. VoiceOver sees one adjustable element. Cells are at least 48 × 64 pt; no surface of its own.

---

## DSCountdown  ✅

`Components/DSCountdown.swift`. No dependencies beyond the core.

```swift
DSCountdown(to target: Date, accent: Color? = nil, haptic: DSHapticStyle = .success, accessibilityLabel: String = "Time remaining", onFinish: (() -> Void)? = nil)
```

A live countdown in a row of flat `theme.subtleFill` tiles (days, hours, minutes, seconds; minutes and seconds always, hours from 1 h left, days from 1 day left) whose digits roll down with `.numericText(countsDown: true)` on `springSnappy`. A `.task(id: target)` loop sleeps to each whole-second boundary before the target (no `Timer`), so it never drifts. The last ten seconds fill the seconds tile with the accent; zero fires `haptic` once and calls `onFinish` once (quietly, with no haptic, when the target had already passed). The rules are `DSCountdownLogic` (internal, unit-tested): `remainingSeconds` (rounded up, never negative, capped), `parts`, `units`, `digits`, `delayToNextTick`, `isUrgent`, `accessibilityValue` ("1 day, 2 hours, 5 seconds") and a `Tracker` that fires the finish once. VoiceOver sees one element with the "updates frequently" trait.

---

## DSStoryProgress  ✅

`Components/DSStoryProgress.swift`. No dependencies beyond the core.

```swift
DSStoryProgress(currentPage: Binding<Int>, numberOfPages: Int, duration: TimeInterval = 5, isPaused: Bool = false, accent: Color? = nil, accessibilityLabel: String = "Story", onFinish: (() -> Void)? = nil)
```

The segmented bar across the top of a story: `theme.subtleFill` capsules, one per page, full before `currentPage`, empty after it, and the current one filling with the accent over `duration` from a `TimelineView(.animation(paused:))` clock (paused while `isPaused`, finished or empty). A `.task(id:)` keyed on page, pause, duration and count sleeps until the page's time runs out, then sets `currentPage` to the next page, or calls `onFinish` once after the last one and holds it full. A new page always starts from zero; a pause banks the time run and a resume continues from it. Skipped segments spring (`springSnappy`) to full or empty; the new current one starts empty at once. The rules are `DSStoryProgressLogic` (internal, unit-tested): `displayedPage`, `duration` (bad values fall back to 5 s), `fill`, `next` (`.advance(to:)` / `.finish`), `step` and `accessibilityValue` ("2 of 5"), plus `DSStoryProgressClock` (wall-clock elapsed time with pause, resume, restart on a new page and finish). VoiceOver sees one adjustable element ("Story, 2 of 5"); a step fires `.selection`. Reduce Motion drops the skip spring.

---

## DSPasswordStrength  ✅

`Components/DSPasswordStrength.swift`. No dependencies beyond the core.

```swift
DSPasswordStrength(password: String, minLength: Int = 8, haptic: DSHapticStyle = .light, accessibilityLabel: String = "Password strength")
DSPasswordStrength.level(of: String, minLength: Int = 8) -> DSPasswordStrengthLevel   // .empty .weak .fair .good .strong (Comparable)
```

A strength meter for a new password: four flat `theme.subtleFill` capsules whose filled segments grow from the leading edge on `springSnappy` in `palette.error` / `.warning` / `.success`, over the level ("Weak" … "Strong") and one hint ("Add a number", "Avoid common passwords"). The rules are `DSPasswordStrengthLogic` (internal, unit-tested): `analyze` (length, kinds of character, distinct characters, a common password with digits and symbols around it, a straight run of four), `level` (Weak below `minLength`, common, or ≤ 3 distinct; otherwise one point per kind plus length bonuses at `minLength + 4`, ×2 and ×3, minus one for a run: ≤ 2 Fair, 3–4 Good, 5+ Strong), `hint`, `filledSegments`, `accessibilityValue`, `firesHaptic` (only on becoming Strong) and `announcement`. VoiceOver sees one element ("Fair. Add a number"); level changes are announced. Reduce Motion fades segments instead of growing them.

---

## DSSwipeDeck  ✅

`Components/DSSwipeDeck.swift`. No dependencies beyond the core.

```swift
DSSwipeDeck(_ items: Binding<[Item]>, leftLabel: String = "Pass", rightLabel: String = "Like",
            haptic: DSHapticStyle = .medium, onSwipe: (Item, DSSwipeDirection) -> Void = { _, _ in },
            @ViewBuilder content: (Item) -> Content)   // Item: Identifiable; DSSwipeDirection: .left .right
```

A stack of cards to decide on one at a time. The top card follows the finger 1:1 (in global space), leans up to 12° around its bottom edge, and on release leaves past 40% of the width or on a flick (moved 10%, predicted to travel a full width the same way); otherwise it springs back on `springSnappy`. A leaving card flies 1.6 widths out on `springSnappy`, then the deck removes it from the binding on `springSmooth` and calls `onSwipe`. Up to three `.solid` cards are drawn; each one back is 5% smaller (anchored at the bottom) and `DSSpacing.sm` lower, and the next card's depth shrinks with the drag's progress so it is in place when the top card leaves. The rules are `DSSwipeDeckLogic` (internal, unit-tested): `progress`, `isArmed`, `decision`, `lean`, `exitOffset`, `depth`, `scale`, `offset`, `visibleCount`, `accessibilityValue` and `announcement`. Haptics: one `.selection` per crossing of the line, `haptic` on leaving. VoiceOver: the top card is one element ("4 cards left") with the two labels as actions, and every decision is announced. Reduce Motion: no lean, a commit fades the card in place.

---

## DSHeatmap  ✅

`Components/DSHeatmap.swift`. No dependencies beyond the core.

```swift
DSHeatmap(_ values: [Date: Double], weeks: Int = 16, through end: Date = .now, selection: Binding<Date?>? = nil, accent: Color? = nil, accessibilityLabel: String = "Activity")
```

A calendar heatmap: a column per week (rows follow `calendar.firstWeekday`), a square `RoundedRectangle` per day with `DSRadius.xs` corners and `DSSpacing.xxs` gaps, in an `HStack` of `VStack`s that fills the offered width. Month names (`caption2`) hang off the column where a month begins. Each day's summed total gets a level: 0 is a flat wash (`washSurface` on a backdrop, `palette.border` off one), 1–4 are the accent at 30/55/80/100% by its share of the busiest day on screen. A tap (one `onTapGesture` on the grid, mapped to a cell from the measured size) toggles `selection`: the cell scales to 1.35 with `.sm` shadow and the rest dim to 45%, on `springSnappy`, with a `.selection` haptic. Cells pop in as a diagonal wave (0.012 s per diagonal, capped at 0.4 s). The rules are `DSHeatmapLogic` (internal, unit-tested): `columns` (DST-safe, `nil` after `end`), `totals`, `peak`, `level`, `cell(at:)`, `step`, `accessibilityValue`, `summary`, `monthLabels` and `revealDelay`. VoiceOver sees one element (adjustable with a binding). Reduce Motion: no wave, the selection fades.

---

## DSBreakdownBar  ✅

`Components/DSBreakdownBar.swift`. Depends on `DSFlowLayout` (the legend).

```swift
DSBreakdownBar(_ segments: [DSBreakdownSegment], total: Double? = nil, selection: Binding<String?>? = nil, restLabel: String = "free", showsLegend: Bool = true, accessibilityLabel: String = "Breakdown")
DSBreakdownSegment(_ label: String, value: Double, color: Color? = nil)
```

One bar split into parts by share: storage, a budget, macros, a poll, a week's hours. Parts are `RoundedRectangle`s (`DSRadius.xs`) laid side by side in an `HStack` with `DSSpacing.xxxs` gaps, 12 pt tall in a 20 pt row; each is as wide as its share of the room left after the gaps, and a part with any share is at least 4 pt wide (the others give up the difference). With a `total` larger than the sum, the rest of the bar is a flat wash (`washSurface` on a backdrop, `palette.border` off one). Parts without a color take a ramp of the theme accent, from 100% down to 30%. A legend in a `DSFlowLayout` names each part with a dot and a percentage; percentages use the largest remainder so they add up to 100, and a tiny part reads "<1%". With a `selection` binding, a tap on a part (one `onTapGesture` on the bar, mapped from the measured width) or its legend entry toggles it: it grows to 20 pt with an `.sm` shadow and the rest dim to 40%, on `springSnappy`, with a `.selection` haptic; a tap on the free space clears it. Parts grow in from the leading edge one after another (`springSmooth`, 0.06 s apart, capped at 0.36 s). The rules are `DSBreakdownBarLogic` (internal, unit-tested): `shares`, `percentages`, `percentText`, `widths`, `piece(atX:)`, `opacity(at:count:)`, `step`, `accessibilityValue`, `summary` and `revealDelay`. VoiceOver sees one element (adjustable with a binding). Reduce Motion: no entrance, the selection fades.

---

## dsConfetti  ✅

`Animation/DSConfetti.swift`.

```swift
.dsConfetti(trigger: some Equatable, origin: UnitPoint = .center, count: Int = 80, haptic: DSHapticStyle? = nil)
```

Pure `Canvas` in a `TimelineView` that pauses when the last burst ends. Closed-form physics (gravity + exponential drag, spin, flutter) from a seeded SplitMix64, so it's testable; count clamped to 150. Colors: the accent, the theme ink, a lighter tint of each and the ink again for weight (for contrast on every page tone). Draws inside the view it's attached to, so attach it to a container that covers the area. Removed under Reduce Motion; no haptic by default because the triggering action usually has one.

---

## dsSurge  🧪 beta

`Animation/DSSurge.swift`, `Motion/DSSurge*.swift`, `Haptics/DSCoreHaptics.swift`. A deep haptic swell and a field of light on one curve.

```swift
.dsSurge(_ curve: DSSurgeCurve = .rise, trigger: some Equatable, tint: Color? = nil)
DSSurgeCurve(keyframes: [DSSurgeCurve.Keyframe], duration: TimeInterval, sharpness: Double = 0.1, popAt: Double? = nil)
// .rise (0→1 + pop, 2.4s) · .fall (1→0, 1.6s) · .charge (hum → swell + pop, 3.0s)
```

Keyframes of progress → intensity become `hapticIntensityControl` points one for one over a single `.hapticContinuous` event (sharpness `0.05...0.2`: deep, not buzzy), and the light samples the same keyframes with the same linear interpolation from the same start instant — so the two agree by construction (`DSSurgeTests` checks 1001 instants per preset). Presets are 16 keyframes baked from easing functions. The pop is a separate transient so the curve can't soften it; a radial burst fires with it. Intensity sets mote rate, speed and size, halo strength and a ≤4% content swell. Motes follow the host's outline as a capsule (arc-length parameterised), gathering inward while the curve builds and drifting out while it falls. One package-wide `CHHapticEngine` (`DSCoreHaptics`, internal): lazy, never recreated, restarts after `stoppedHandler`, rebuilds players after `resetHandler`. Reduce Motion: haptic at 60% duration, halo fade only. Reduce Transparency: no motes. Inactive scene: nothing drawn; idle: no timeline.

---

## dsScrollReveal  ✅

`Animation/DSScrollEffects.swift`. The scroll-coupled member of the motion vocabulary, built on `scrollTransition(.interactive)`: a view is at full presence inside the scroll view's visible area and recedes (scale + opacity) as it crosses the leading or trailing edge, and returns when the user scrolls back. Unlike `dsPopIn` / `dsStaggerIn` (one-shot, `onAppear`) it is bidirectional and reversible.

```swift
func dsScrollReveal(_ intensity: DSScrollRevealIntensity = .medium) -> some View
// .subtle / .medium / .strong -> DSMotion.scrollReveal{Subtle,Medium,Strong}{Scale,Opacity}
```

The edge values are `DSMotion` tokens (0.96/0.65, 0.90/0.40, 0.80/0.15 for scale/opacity). The amount is `DSScrollRevealMath.effect(for:phaseValue:reduceMotion:)` (interpolated by `|phase.value|`, clamped, unit-tested). Axis is inferred from the scroll view. Only render transforms are touched, so nothing reflows. Centre emphasis needs a peeking carousel (`contentMargins` + `containerRelativeFrame`), because the effect keys off the visible-area edge. No haptics. Under Reduce Motion every item rests at scale 1 / opacity 1. Docs: [DSScrollReveal.md](components/DSScrollReveal.md).
## DSMarquee  ✅

`Components/DSMarquee.swift`.

```swift
DSMarquee(velocity: CGFloat = 40,          // points/second; 0 disables scrolling
          spacing: CGFloat = DSSpacing.xxxl, // gap between the looping copies
          fade: CGFloat = DSSpacing.lg) {    // edge-fade width per side; 0 = hard edges
    content
}
```

Generic over any single-line content. Scrolls only when the content overflows its width; otherwise static and left-aligned with no fade. The loop is two copies laid end to end with `spacing`, translated by one copy's width + gap and wrapped, so the seam never shows. Width is measured with `onGeometryChange` (iOS 18 / macOS 15); the scrolling layer samples its offset from a `TimelineView(.animation)` (pure `DSMarqueeMath.offset`), so it stops ticking off-screen and needs no remount when the measurement changes. Edges are softened with a gradient `.mask` (never a border). No haptics (ambient, not interactive). Reduce Motion: shown static from the start with a trailing fade, not frozen mid-scroll. Accessibility: content exposed as one combined element; the looping and measuring copies are hidden.
## DSFlowLayout  ✅

`Layout/DSFlowLayout.swift`. A `Layout`, not a container view, so it is called like a stack: `DSFlowLayout { … }`.

```swift
DSFlowLayout(spacing: CGFloat = DSSpacing.xs, lineSpacing: CGFloat = DSSpacing.xs,
             alignment: HorizontalAlignment = .leading) { content }
```

Greedy first-fit row packing for tag clouds, filter chips and keyword lists: items fill a row until the next would overflow the proposed width, then wrap. It fills a finite proposed width (so `.center` / `.trailing` have room) and shrinks to its widest row when offered none; an infinite proposal is never echoed back as its size. An item wider than the container is measured again at the container width, so text wraps instead of overflowing. Shorter items sit centred in their row, and right-to-left mirrors the rows. Pure SwiftUI: no `GeometryReader`, no preference keys. No color, fill or haptics of its own (a layout positions, it never paints); style the chips inside it. Reflow animates on-system when the caller wraps content changes in `withAnimation`, which SwiftUI does not turn off under Reduce Motion, so pass `nil` there (the docs snippet does). The packing is pure and unit-tested (`DSFlowLayout.pack`), plus a test that runs it through SwiftUI's own sizing. Full page: [docs/components/DSFlowLayout.md](components/DSFlowLayout.md).

---

## Layout  ✅

`DSScreen(backgroundColor: Color? = nil, backdrop: Bool = false) { }` · `DSHorizontalScroll(spacing:)` · `DSVStack(spacing: .md, alignment: .leading)` · `DSHStack(spacing: .sm, alignment: .center)` · `DSGrid(minItemWidth: 160, spacing: .md)`. For wrapping rows of chips and tags, see [DSFlowLayout](#dsflowlayout).

---

## ComponentCatalog (internal)

`Preview/ComponentCatalog.swift`. Not part of the public API: an Xcode `#Preview` that lists every component with variants, theme dots and a backdrop toggle. Use it for the manual walkthrough. `Preview/DSPreviewSupport.swift` holds the shared `DSPreviewThemeDots`.
