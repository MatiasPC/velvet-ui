# Recording clips for X with the simulator

VelvetGallery has a "recording stage" for every component: a chrome-free,
centered view on a clean background, built to be screen-recorded in the iOS
Simulator and posted as a vertical clip (X). The repo itself carries a single
image, the [README screenshot](#the-readme-screenshot).

## Prerequisites

- Xcode with an iPhone simulator (default: **iPhone 16 Pro**).
- `ffmpeg`: `brew install ffmpeg`.

## One command

```bash
scripts/record-stage.sh <StageID> [seconds=8] [background=neutral] [appearance=light]
scripts/record-stage.sh DSToggle 8 sunset dark
```

It boots the simulator (`$VELVET_SIM`, default `iPhone 16 Pro`), overrides the
status bar (9:41, full battery), builds and installs the Gallery, launches the
stage with autoplay on, records, and writes the X clip to `clips/<StageID>.mp4`
(gitignored). Stages that need a
gesture (see the table) don't play themselves: when the script prints
`==> Recording`, perform the gesture in the Simulator window with the mouse, or
use the manual path.

`VELVET_RAW_ONLY=/path/clip.mov` skips ffmpeg and just saves the raw recording.

## Manual path

1. Run the Gallery, open **Recording → Recording stages**.
2. Pick a background (Neutral, Sunset, Aurora, Lagoon), appearance and autoplay.
3. Tap a stage. It fills the screen with no chrome. **Long-press the
   background for 1 second to exit** (on the full-screen example flows,
   long-press the top edge).
4. Record from a terminal:
   ```bash
   xcrun simctl io booted recordVideo --codec=h264 --force raw.mov
   ```
   Stop with Ctrl-C.

Launch arguments open a stage directly (they are also remembered by the
in-app pickers):

```bash
xcrun simctl launch booted com.matiasperaltacharro.VelvetGallery \
  -VelvetStage Hero -VelvetStageBackground sunset \
  -VelvetAppearance dark -VelvetStageAutoplay NO \
  -AppleLanguages "(en)" -AppleLocale en_US
```

Invalid values fall back to defaults. The last two arguments force English and US formatting, so prices read "$115.00" whatever the Mac's region is; `scripts/record-stage.sh` passes them too.

### Gesture stages

Use the mouse in the Simulator window: click and drag to slide the
`DSSlideToConfirm` knob, click to press buttons. Start recording first, then
interact; trim the head and tail afterwards. The Simulator has no haptics.

## Status bar

Stages hide the app's status bar. If you record the whole Simulator screen
anyway, set a clean one:

```bash
xcrun simctl status_bar booted override --time 9:41 --batteryState charged \
  --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl status_bar booted clear   # restore
```

## ffmpeg by hand

The simulator frame is taller than 9:16, so crop the center first.

```bash
CROP="crop=iw:trunc(iw*16/9/2)*2:0:(ih-trunc(iw*16/9/2)*2)/2"

# MP4 for X
ffmpeg -i raw.mov -vf "$CROP,scale=1080:1920:flags=lanczos,fps=30" \
  -c:v libx264 -pix_fmt yuv420p -movflags +faststart -an clips/DSToggle.mp4
```

## Specs

| Target | Format |
| --- | --- |
| X | vertical 9:16 MP4, 1080x1920, H.264, 30 fps, 5-10 s, no audio, at most 512 MB. The full-screen example flows keep the device height instead (1080x2348), which X also accepts. |

Name files after the stage ID. MP4s go in `clips/<StageID>.mp4`, which is
gitignored. Post them, don't commit them.

## The README screenshot

`docs/media/showcase.png` is the only component image in the repo: the
`Showcase` stage on an iPad Pro 13-inch in portrait, cropped to the content.
Component pages don't carry media. To regenerate it, build the Gallery for that
simulator, install it, then:

```bash
xcrun simctl launch booted com.matiasperaltacharro.VelvetGallery \
  -VelvetStage Showcase -VelvetStageBackground sunset \
  -VelvetAppearance light -VelvetStageAutoplay NO \
  -AppleLanguages "(en)" -AppleLocale en_US
xcrun simctl io booted screenshot raw.png    # wait for the rings to fill first
sips -c 1340 2064 raw.png --out cropped.png
sips -Z 1600 cropped.png --out docs/media/showcase.png
```

## Stages

| Stage ID | While recording |
| --- | --- |
| `Showcase` | The static spread behind the README screenshot. Nothing moves. |
| `Hero` | Toggle, step the quantity, then drag the knob to the end and release. Manual. |
| `DSButton` | Click each button (press feedback). Manual. |
| `DSIconButton` | Click the three icon buttons in turn. Manual. |
| `DSCard` | Click the card to show its press. Manual. |
| `DSFlipCard` | Autoplay: turns the card over every 1.8 s. Tap it by hand too. |
| `DSTiltCard` | Click and drag across the card, then release (tilt, sheen, spring back). Manual. |
| `DSTextField` | Click a field and type an email; type a password. Manual. |
| `DSCodeField` | Autoplay: types a 6-digit code, then shows success. |
| `DSBadge` | Nothing moves; record a still moment or screenshot. |
| `DSAvatar` | Nothing moves; record a still moment or screenshot. |
| `DSAvatarGroup` | Autoplay: people join one at a time (pop-in, then the +N bubble), then leave. |
| `DSListCell` | Click rows to show the press. Manual. |
| `DSToast` | Autoplay: toasts ride in from the bottom, one replaces another, the rest leave by themselves. Manual: tap a button, then flick the toast away. |
| `DSEmptyState` | Click "Compose". Manual. |
| `DSSegmentedControl` | Autoplay: walks Day, Week, Month. |
| `DSToggle` | Autoplay: flips the switch. |
| `DSRating` | Autoplay: fills the five stars. |
| `DSPageControl` | Autoplay: advances the pages. |
| `DSStepper` | Autoplay: steps up, then down. |
| `DSSlider` | Autoplay: the volume and price knobs glide to new values, the price one stepping through its notches. Drag either by hand. |
| `DSSlideToConfirm` | Drag the knob to the end, release. Manual. |
| `DSHoldToConfirm` | Press and hold until the ring closes; release early once to show the spring back. Manual; it re-arms itself after 2.5 s. |
| `DSThinkingIndicator` | Runs on its own. |
| `DSTypewriterText` | Runs on its own. |
| `DSExpandableText` | Tap Show more, then Show less. Manual. |
| `Progress` | Autoplay: fills 0 to 100 %. |
| `Motion` | Runs on its own (breathe, edge sweep, hue drift; jiggle and pop-in repeat). |
| `DSActivityRings` | Autoplay: drains the rings, refills them part way, then closes them one at a time (glow and haptic). |
| `DSTabBar` | Autoplay: walks the four tabs (capsule slide, symbol swap, bounce). |
| `DSCarousel` | Autoplay: advances a page every 1.6 s and wraps. Swipe it by hand for the depth effect. |
| `DSSheet` | Autoplay: presents the sheet, holds, dismisses. |
| `DSTimeline` | Autoplay: an order moves through four steps (connector fills, node lights, haptic), then cuts back to the start. |
| `DSNumberTicker` | Autoplay: rolls a balance through a sequence (including 99.99 → 100.05). |
| `Charts` | Autoplay: shuffles the data every 2 s (line morph, bars regrow). Drag across the bars to scrub. |
| `DSSkeleton` | Autoplay: loading → loaded → loading. |
| `DSSuccessCheck` | Autoplay: replays the seal every 2.5 s. |
| `DSRadioGroup` | Autoplay: selects Free, Pro, Team in turn (highlight slides, indicator pops). |
| `DSScrollReveal` | Autoplay: the feed scrolls down and back up. Manual: scroll it yourself. |
| `DSConfetti` | Autoplay: a burst every 2.5 s. Looks best on Aurora or Lagoon, dark. |
| `DSCheckbox` | Autoplay: checks three items one by one (tick draws on), then unchecks them. |
| `DSAudioBars` | Autoplay: a simulated voice drives the level for a few seconds, then the bars ease to rest. |
| `DSDisclosureGroup` | Autoplay: opens the three FAQ rows in turn (one open at a time), then closes them all. Tap a row by hand to see the press and the spring. |
| `DSSignaturePad` | A delivery card: "Sign to accept delivery", the pad, a stroke count and an Accept button that unlocks after 40 pt of ink. No autoplay: sign by hand for the ink's thick and thin, the placeholder fading and the Clear button springing in. |
| `DSWaveform` | A 0:42 voice message with its time beside it. Autoplay: it plays to 0:25, then the playhead springs to a quarter and to the end, and starts over. Drag by hand for the playhead, the loupe and the stop at each end. |
| `DSCompareSlider` | A landscape in grey on the left and in colour on the right, split at the middle. Autoplay: the handle springs to 15%, then 85%, then back to the middle (watch the side labels fade). Drag by hand for the knob's lift and the stop at each end. |
| `DSRulerPicker` | A height ruler, 120–220 cm, under a large read-out. Autoplay: the tape springs to 182, 164, both ends, then back to 170. Drag and flick it by hand for the glide, the ticks and the stop at each end. |
| `DSBreakdownBar` | 100 GB of storage: Photos 45, Apps 25, System 10, 20 free. Autoplay: the selection lifts Photos, Apps and System in turn (the rest dim), then clears. Relaunch to see the parts grow in; tap by hand for the tick. |
| `DSHeatmap` | Twelve weeks of workouts ending today. Autoplay: the selection lifts a day two days back, then 9, 30, 61 and 5 days back, then today, then clears (the rest dim while one is lifted). Relaunch to see the entrance wave; tap cells by hand for the tick. |
| `DSSwipeDeck` | A deck of five trips with "Skip" / "Save", a tally and a "Start over" button. Autoplay: the top trip is saved or skipped every couple of seconds (it scales and fades), then the deck refills. Drag by hand for the lean, the chips, the tick at the line and the fly-out. |
| `DSPasswordStrength` | A sign-up card with a visible password field. Autoplay: the password grows from empty to "sunflower7!Kite" (Weak, Fair, Good, Strong; the haptic lands at Strong), then "password1" drops it to Weak. Type by hand to watch the hint change. |
| `DSCountdown` | A sale countdown with days to go, and a twelve-second "resend the code" countdown (the last ten seconds in accent). Autoplay: when it reaches zero it restarts after a beat; without autoplay, tap "Resend code". |
| `DSStoryProgress` | Four trip stories, three seconds each, in a glass card with Previous, Pause / Play, Next and "Watch again". Autoplay: the segments fill and the stories move on by themselves; after the last one they start again after a beat. Tap Next or Previous by hand to see the passed segments spring. |
| `DSDayStrip` | Autoplay: the selection springs to tomorrow, then two, four and three days out, and back to today (the strip recentres each time). Tap days by hand for the press dip and the tick. |
| `DSTagField` | Autoplay: skills are added and removed in a loop (pills pop in and out). Type by hand for the commit tick, a duplicate for the wiggle, and a fifth skill to hit the limit. |
| `DSSectionIndex` | A contact list (A…W) in a glass card with the index on its trailing edge and a "Jumped to" read-out. No autoplay: touch a letter, then slide along the column for the fan, the bubble and a tick per letter. |
| `DSReactionBar` | Autoplay: the reaction moves from ❤️ to 😂 to 👍 and back to none (the dot springs between them, quietly). Slide across the bar by hand for the swell and the ticks, let go for the jump, and pick the same emoji again to take it back. |
| `DSCircularSlider` | Autoplay: the thermostat springs between a few temperatures, including both ends. Drag around the ring by hand, then into the gap at the bottom, to feel it hold at the end. |
| `DSRangeSlider` | Autoplay: the price window glides through a few spans, including the narrowest one ($50). Drag a knob into the other by hand to feel it stop at the gap. |
| `DSKeypad` | Autoplay: types $24.50, then deletes it. Tap the keys by hand for the press dip, and a second "." for the refusal wiggle. |
| `DSLikeButton` | Tap the heart (pop, halo, count rolls), tap it again (quiet), then the star and the bookmark. Manual: the beat belongs to the tap. |
| `OnboardingFlow` | Full screen. Swipe through the pages; pick a theme on page 2 to re-theme everything. Manual. |
| `SettingsFlow` | Full screen. Flip a toggle (toast), open Delete account and slide. Manual. |
| `CheckoutFlow` | Full screen. Step a quantity (total rolls), apply `VELVET`, slide to pay. Manual. |
