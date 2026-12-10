import SwiftUI
import VelvetUI

struct ComponentListView: View {
    /// Examples show Velvet the way an app ships it: on a built-in style, not the
    /// Gallery's neutral one.
    @State private var exampleTheme = DSTheme(style: .sunset)

    var body: some View {
        List {
            Section("Recording") {
                row("Recording stages", "Clean, chrome-free views for clips") { StageListView() }
            }
            Section {
                row("Onboarding", "Four swipeable pages, live theme") { OnboardingFlow() }
                row("Settings", "Grouped rows, sheet, toasts") { SettingsFlow() }
                row("Checkout", "Cart, promo, slide to pay") { CheckoutFlow().dsTheme(exampleTheme) }
            } header: {
                Text("Examples")
            } footer: {
                Text("Example flows built only from Velvet components. Copy one and adapt it.")
            }
            Section("Foundations") {
                row("Theme", "Neutral palette & glass surfaces") { ThemeScreen() }
                row("Typography", "Every text style") { TypographyScreen() }
                row("Layout", "Stacks & grids") { LayoutScreen() }
                row("Motion", "Ambient primitives") { MotionScreen() }
                row("Scroll Reveal", "Rows recede at the edges") { ScrollRevealScreen() }
            }
            Section("Actions") {
                row("Buttons", "Variants, sizes, states") { ButtonsScreen() }
                row("Slide to Confirm", "Drag to commit") { SlideToConfirmScreen() }
                row("Hold to Confirm", "Press until the ring closes") { HoldToConfirmScreen() }
            }
            Section("Navigation") {
                row("Tab Bar", "Floating glass bar, sliding accent") { TabBarScreen() }
                row("Section Index", "Jump through a long list by letter") { SectionIndexScreen() }
            }
            Section("Containers") {
                row("Cards", "Glass containers") { CardsScreen() }
                row("Carousel", "Snapping, peeking, with depth") { CarouselScreen() }
                row("Flip Card", "Two-sided glass, turns in 3D") { FlipCardScreen() }

                row("Tilt Card", "Tips toward the finger, sliding sheen") { TiltCardScreen() }
                row("Swipe Deck", "Decide on cards one at a time") { SwipeDeckScreen() }
                row("Sheet", "Native sheet, Velvet chrome") { SheetScreen() }
                row("Flow Layout", "Wraps to new rows, reflows with a spring") { FlowLayoutScreen() }
                row("Disclosure Group", "Glass accordion that springs open") { DisclosureGroupScreen() }
            }
            Section("Inputs") {
                row("Text Field", "Inputs & validation") { TextFieldScreen() }
                row("Code Field", "OTP entry") { CodeFieldScreen() }
                row("Tag Field", "Type words, get tags") { TagFieldScreen() }
                row("Password Strength", "A meter that fills as it gets stronger") { PasswordStrengthScreen() }
                row("Toggle", "Switches") { ToggleScreen() }
                row("Checkbox", "Pick any, with a drawn tick") { CheckboxScreen() }
                row("Segmented Control", "Pick one") { SegmentedControlScreen() }
                row("Day Strip", "Pick a day, nearby days one tap away") { DayStripScreen() }
                row("Radio Group", "Pick one from a list") { RadioGroupScreen() }
                row("Chip", "Selectable pills that wrap") { ChipScreen() }
                row("Stepper", "Numeric input") { StepperScreen() }
                row("Slider", "Continuous value, optional notches") { SliderScreen() }
                row("Range Slider", "Two knobs, a span between them") { RangeSliderScreen() }
                row("Circular Slider", "A value on a dial") { CircularSliderScreen() }
                row("Ruler Picker", "A tape of ticks under a fixed needle") { RulerPickerScreen() }
                row("Waveform", "Scrub a clip by its loudness") { WaveformScreen() }
                row("Signature Pad", "Sign with a finger, export the ink") { SignaturePadScreen() }
                row("Compare Slider", "Before and after, split by a handle") { CompareSliderScreen() }
                row("Rating", "Star input") { RatingScreen() }
                row("Like Button", "A pop and a halo on the way in") { LikeButtonScreen() }
                row("Reaction Bar", "Slide across emoji, let go to react") { ReactionBarScreen() }
                row("Keypad", "Amounts and passcodes") { KeypadScreen() }
                row("Page Control", "Paged content") { PageControlScreen() }
            }
            Section("Data Display") {
                row("Badges & Avatars", "Status marks & identity") { BadgesAvatarsScreen() }
                row("Lists", "Rows & sections") { ListsScreen() }
                row("Expandable Text", "Long copy that springs open") { ExpandableTextScreen() }
                row("Number Ticker", "Digits roll like an odometer") { NumberTickerScreen() }
                row("Countdown", "Time left, rolling down to zero") { CountdownScreen() }
                row("Story Progress", "Segments that fill, then move on by themselves") { StoryProgressScreen() }
                row("Timeline", "Nodes and a connector that fills") { TimelineScreen() }
                row("Charts", "Sparkline & scrubbable bars") { ChartsScreen() }
                row("Heatmap", "A cell per day, busier days deeper") { HeatmapScreen() }
                row("Breakdown Bar", "One bar split into parts by share") { BreakdownBarScreen() }
                row("Activity Rings", "Goals that fill, close and glow") { ActivityRingsScreen() }
            }
            Section("Feedback") {
                row("Toast", "Transient feedback") { ToastScreen() }
                row("Empty State", "Nothing here yet") { EmptyStateScreen() }
                row("Progress & Loading", "Determinate & shimmer") { ProgressLoadingScreen() }
                row("Skeleton", "Placeholders that match the layout") { SkeletonScreen() }
                row("Success Check", "Ring, check and a pop on the beat") { SuccessCheckScreen() }
                row("Confetti", "A themed burst on any trigger") { ConfettiScreen() }
                row("Surge", "Deep haptics and light, on one curve") { SurgeScreen() }
                row("Thinking Indicator", "Ambient processing") { ThinkingIndicatorScreen() }
                row("Audio Bars", "An equaliser for live audio") { AudioBarsScreen() }
                row("Marquee", "Overflowing content scrolls in a loop") { MarqueeScreen() }
                row("Typewriter Text", "Typed reveal") { TypewriterTextScreen() }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(DSColors.backgroundPrimary.ignoresSafeArea())
        .navigationTitle("Velvet UI")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { AppearanceMenu() } }
    }

    private func row<Destination: View>(
        _ title: String,
        _ caption: String,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        NavigationLink {
            destination()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).ds(.body)
                Text(caption).ds(.footnote, color: DSColors.textSecondary)
            }
        }
        .listRowBackground(DSColors.backgroundSecondary)
    }
}
