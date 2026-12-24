import SwiftUI
import VelvetUI

/// Dispatches a `Stage` to its isolated view. Content only — no title, caption
/// or chrome — centred inside the 9:16 safe region of the screen.
struct StageView: View {
    let stage: Stage
    let autoplay: Bool

    var body: some View {
        switch stage {
        case .Showcase:            ShowcaseStage()
        case .Hero:                HeroStage()
        case .DSButton:            ButtonStage()
        case .DSIconButton:        IconButtonStage()
        case .DSCard:              CardStage()
        case .DSFlipCard:          FlipCardStage(autoplay: autoplay)
        case .DSTextField:         TextFieldStage()
        case .DSCodeField:         CodeFieldStage(autoplay: autoplay)
        case .DSBadge:             BadgeStage()
        case .DSAvatar:            AvatarStage()
        case .DSListCell:          ListCellStage()
        case .DSToast:             ToastStage(autoplay: autoplay)
        case .DSEmptyState:        EmptyStateStage()
        case .DSSegmentedControl:  SegmentedControlStage(autoplay: autoplay)
        case .DSToggle:            ToggleStage(autoplay: autoplay)
        case .DSRating:            RatingStage(autoplay: autoplay)
        case .DSPageControl:       PageControlStage(autoplay: autoplay)
        case .DSStepper:           StepperStage(autoplay: autoplay)
        case .DSSlider:            SliderStage(autoplay: autoplay)
        case .DSSlideToConfirm:    SlideToConfirmStage()
        case .DSHoldToConfirm:     HoldToConfirmStage()
        case .DSThinkingIndicator: ThinkingIndicatorStage()
        case .DSTypewriterText:    TypewriterTextStage()
        case .Progress:            ProgressStage(autoplay: autoplay)
        case .Motion:              MotionStage()
        case .DSActivityRings:     ActivityRingsStage(autoplay: autoplay)
        case .DSTabBar:            TabBarStage(autoplay: autoplay)
        case .DSCarousel:          CarouselStage(autoplay: autoplay)
        case .DSSheet:             SheetStage(autoplay: autoplay)
        case .DSNumberTicker:      NumberTickerStage(autoplay: autoplay)
        case .DSTimeline:          TimelineStage(autoplay: autoplay)
        case .Charts:              ChartsStage(autoplay: autoplay)
        case .DSSkeleton:          SkeletonStage(autoplay: autoplay)
        case .DSAvatarGroup:       AvatarGroupStage(autoplay: autoplay)
        case .DSSuccessCheck:      SuccessCheckStage(autoplay: autoplay)
        case .DSConfetti:          ConfettiStage(autoplay: autoplay)
        case .DSSurge:             SurgeStage(autoplay: autoplay)
        case .DSRadioGroup:        RadioGroupStage(autoplay: autoplay)
        case .DSCheckbox:          CheckboxStage(autoplay: autoplay)
        case .DSAudioBars:         AudioBarsStage(autoplay: autoplay)
        case .DSScrollReveal:      ScrollRevealStage(autoplay: autoplay)
        case .DSMarquee:           MarqueeStage(autoplay: autoplay)
        case .DSFlowLayout:        FlowLayoutStage(autoplay: autoplay)
        case .DSChip:              ChipStage(autoplay: autoplay)
        case .DSTiltCard:          TiltCardStage()
        case .DSDisclosureGroup:   DisclosureGroupStage(autoplay: autoplay)
        case .DSExpandableText:    ExpandableTextStage()
        case .DSLikeButton:        LikeButtonStage()
        case .DSKeypad:            KeypadStage(autoplay: autoplay)
        case .DSRangeSlider:       RangeSliderStage(autoplay: autoplay)
        case .DSCircularSlider:    CircularSliderStage(autoplay: autoplay)
        case .DSReactionBar:       ReactionBarStage(autoplay: autoplay)
        case .DSSectionIndex:      SectionIndexStage()
        case .DSTagField:          TagFieldStage(autoplay: autoplay)
        case .DSDayStrip:          DayStripStage(autoplay: autoplay)
        case .DSCountdown:         CountdownStage(autoplay: autoplay)
        case .DSStoryProgress:     StoryProgressStage(autoplay: autoplay)
        case .DSPasswordStrength:  PasswordStrengthStage(autoplay: autoplay)
        case .DSSwipeDeck:         SwipeDeckStage(autoplay: autoplay)
        case .DSHeatmap:           HeatmapStage(autoplay: autoplay)
        case .DSRulerPicker:       RulerPickerStage(autoplay: autoplay)
        case .DSWaveform:          WaveformStage(autoplay: autoplay)
        case .DSBreakdownBar:      BreakdownBarStage(autoplay: autoplay)
        case .DSSignaturePad:      SignaturePadStage()
        case .DSCompareSlider:     CompareSliderStage(autoplay: autoplay)
        case .OnboardingFlow:      OnboardingFlowStage()
        case .SettingsFlow:        SettingsFlowStage()
        case .CheckoutFlow:        CheckoutFlowStage()
        }
    }
}

// MARK: - Showcase

/// The one screenshot the README shows: a static spread of components, three
/// columns wide, framed for an iPad in portrait (one column on a phone).
/// See docs/RECORDING.md.
private struct ShowcaseStage: View {
    @DSThemed private var theme
    @Environment(\.horizontalSizeClass) private var sizeClass

    @State private var notifications = true
    @State private var quantity = 2
    @State private var code = "428519"
    @State private var period = "Week"
    @State private var selectedBar: Int? = 3
    @State private var volume = 0.65
    @State private var topics: Set<String> = ["Design", "Research"]
    @State private var rating = 4.5
    @State private var tab = "Home"

    private let tabs = [
        DSTabItem("Home", value: "Home", icon: "house", selectedIcon: "house.fill"),
        DSTabItem("Search", value: "Search", icon: "magnifyingglass"),
        DSTabItem("Inbox", value: "Inbox", icon: "tray", badge: 3)
    ]
    private let trend: [Double] = [12, 18, 14, 22, 19, 27, 24, 31, 28, 36]
    private let bars: [Double] = [12, 18, 9, 22, 15, 6, 11]
    private let days = ["M", "T", "W", "T", "F", "S", "S"]

    private var rings: [DSRing] {
        [
            DSRing(progress: 0.82, color: theme.palette.error, label: "Move"),
            DSRing(progress: 0.60, color: theme.palette.success, label: "Exercise"),
            DSRing(progress: 0.45, color: theme.palette.info, label: "Stand")
        ]
    }

    var body: some View {
        HStack(alignment: .top, spacing: DSSpacing.lg) {
            VStack(spacing: DSSpacing.lg) {
                checkout
                verification
                DSToast("Saved to your library", type: .success)
                DSTabBar(selection: $tab, items: tabs)
            }
            if sizeClass != .compact {
                VStack(spacing: DSSpacing.lg) {
                    DSSegmentedControl(selection: $period, options: ["Day", "Week", "Month"])
                    revenue
                    volumeCard
                }
                VStack(spacing: DSSpacing.lg) {
                    activity
                    interests
                    review
                }
            }
        }
    }

    private var checkout: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.lg) {
                Text("Checkout").ds(.title2)
                DSToggle("Push notifications", isOn: $notifications)
                HStack {
                    Text("Quantity").ds(.body)
                    Spacer()
                    DSStepper(value: $quantity, in: 1...9)
                }
                DSSlideToConfirm("Slide to pay", confirmedLabel: "Paid") {}
            }
        }
    }

    private var verification: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                Text("Enter your code").ds(.title3)
                DSCodeField(length: 6, code: $code, state: .success)
                DSButton("Continue", isFullWidth: true) {}
            }
        }
    }

    private var revenue: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.lg) {
                VStack(alignment: .leading, spacing: DSSpacing.xxs) {
                    Text("Revenue").ds(.callout, color: DSColors.textSecondary)
                    Text("$36k").ds(.displayMedium)
                }
                DSSparkline(trend, accessibilityLabel: "Revenue trend")
                    .frame(height: 110)
                DSBarChart(bars, labels: days, selection: $selectedBar, accessibilityLabel: "Orders this week")
                    .frame(height: 160)
            }
        }
    }

    private var volumeCard: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.xs) {
                HStack {
                    Text("Volume").ds(.callout, color: DSColors.textSecondary)
                    Spacer()
                    Text("\(Int(volume * 100))%").ds(.numeric)
                }
                DSSlider(value: $volume)
            }
        }
    }

    private var activity: some View {
        DSCard {
            DSActivityRings(rings, size: 168, lineWidth: 16) {
                VStack(spacing: DSSpacing.xxxs) {
                    Text("82%").ds(.title3)
                    Text("today").ds(.caption1, color: DSColors.textSecondary)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var interests: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                Text("Topics").ds(.overline, color: DSColors.textSecondary)
                DSChipGroup(ChipScreen.topics, selection: $topics)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var review: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                HStack {
                    Text("Reviews").ds(.title3)
                    Spacer()
                    DSBadge("New", variant: .soft)
                }
                DSRating(rating: $rating, size: 28)
                DSAvatarGroup(names: ["Ada Lovelace", "John Doe", "Jane Smith", "Bob Marley", "Grace Hopper", "Alan Turing"], maxVisible: 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Hero

private struct HeroStage: View {
    @State private var notifications = true
    @State private var quantity = 2

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.lg) {
                Text("Checkout").ds(.title2)
                DSToggle("Push notifications", isOn: $notifications)
                HStack {
                    Text("Quantity").ds(.body)
                    Spacer()
                    DSStepper(value: $quantity, in: 1...9)
                }
                DSSlideToConfirm("Slide to pay", confirmedLabel: "Paid") {
                    try await Task.sleep(for: .milliseconds(900))
                }
            }
        }
    }
}

// MARK: - Actions

/// Recording stage. "Pay $24.00" counts a payment and starts loading; it stays
/// loading (and ignores taps) until "Cancel order" stops it. The read-out under
/// the buttons is "Payments", whose value is the count the UI test reads back.
private struct ButtonStage: View {
    @State private var isPaying = false
    @State private var payments = 0

    var body: some View {
        VStack(spacing: DSSpacing.md) {
            DSButton("Pay $24.00", variant: .primary, size: .large, isFullWidth: true, isLoading: isPaying) {
                payments += 1
                isPaying = true
            }
            DSButton("Save for later", variant: .secondary, isFullWidth: true) {}
            DSButton("Add a note", variant: .outline, isFullWidth: true) {}
            DSButton("Cancel order", variant: .ghost) {
                isPaying = false
            }
            Text(payments == 0 ? "No payments yet" : "Payments started: \(payments)")
                .ds(.footnote, color: DSColors.textSecondary)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Payments")
                .accessibilityValue("\(payments)")
        }
    }
}

private struct IconButtonStage: View {
    var body: some View {
        HStack(spacing: DSSpacing.lg) {
            DSIconButton(icon: "heart", accessibilityLabel: "Like") {}
            DSIconButton(icon: "square.and.arrow.up", accessibilityLabel: "Share") {}
            DSIconButton(icon: "bookmark", accessibilityLabel: "Save") {}
        }
    }
}

private struct SlideToConfirmStage: View {
    @State private var attempt = 0

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.lg) {
                VStack(alignment: .leading, spacing: DSSpacing.xxs) {
                    Text("Total").ds(.callout, color: DSColors.textSecondary)
                    Text("$24.00").ds(.title1)
                }
                DSSlideToConfirm("Slide to pay $24.00", confirmedLabel: "Paid") {
                    try await Task.sleep(for: .milliseconds(1200))
                }
                .id(attempt)
            }
        }
    }
}

// MARK: - Containers & inputs

private struct CardStage: View {
    var body: some View {
        DSInteractiveCard(action: {}) {
            VStack(alignment: .leading, spacing: DSSpacing.xs) {
                Text("Weekend in Lisbon").ds(.title3)
                Text("3 nights, 2 guests").ds(.callout, color: DSColors.textSecondary)
                Text("$480").ds(.title2).padding(.top, DSSpacing.xs)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct TextFieldStage: View {
    @State private var email = ""
    @State private var password = ""
    @State private var query = ""

    var body: some View {
        DSCard {
            VStack(spacing: DSSpacing.md) {
                DSSearchBar(placeholder: "Search destinations", text: $query)
                DSTextField(label: "Email", placeholder: "you@example.com", icon: "envelope", text: $email, state: emailState)
                DSTextField(label: "Password", placeholder: "••••••••", icon: "lock", text: $password, isSecure: true)
            }
        }
    }

    /// Validates as you type, so the stage shows (and the UI test drives) error and success.
    private var emailState: DSTextFieldState {
        if email.isEmpty { return .normal }
        return email.contains("@") && email.contains(".") ? .success : .error("Enter a valid email")
    }
}

private struct CodeFieldStage: View {
    let autoplay: Bool
    @State private var code = ""
    @State private var state: DSCodeFieldState = .normal
    @State private var submissions = 0
    private let digits = Array("428519")

    var body: some View {
        VStack(spacing: DSSpacing.lg) {
            Text("Enter the code we sent you").ds(.callout, color: DSColors.textSecondary)
            DSCodeField(length: 6, code: $code, state: state) { entered in
                // Interactive only: the recording loop drives `state` itself.
                guard !autoplay else { return }
                submissions += 1
                state = entered == String(digits) ? .success : .error
            }
            if !autoplay {
                // What the UI test reads: how many times `onComplete` fired.
                Text(submissions == 1 ? "Submitted once" : "Submitted \(submissions) times")
                    .ds(.footnote, color: DSColors.textTertiary)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Submissions")
                    .accessibilityValue("\(submissions)")
            }
        }
        .onChange(of: code) { _, newCode in
            // Editing a checked code starts over.
            if !autoplay, newCode.count < digits.count { state = .normal }
        }
        .task(id: autoplay) {
            guard autoplay else { return }
            await stageLoop {
                code = ""
                state = .normal
                await stagePause(0.8)
                for i in digits.indices {
                    guard !Task.isCancelled else { return }
                    code = String(digits[...i])
                    await stagePause(0.45)
                }
                state = .success
                await stagePause(2.0)
            }
        }
    }
}

private struct ToggleStage: View {
    let autoplay: Bool
    @State private var isOn = false
    @State private var compact = false

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                DSToggle("Push notifications", isOn: $isOn)
                HStack {
                    Text("Compact layout").ds(.body)
                        .accessibilityHidden(true)
                    Spacer()
                    DSToggle(isOn: $compact, size: .small)
                        .accessibilityLabel("Compact layout")
                        .accessibilityIdentifier("toggle.compact")
                }
            }
        }
        .task(id: autoplay) {
            guard autoplay else { return }
            await stageLoop {
                await stagePause(1.2)
                isOn.toggle()
            }
        }
    }
}

private struct StepperStage: View {
    let autoplay: Bool
    @State private var quantity = 1

    var body: some View {
        DSCard {
            VStack(spacing: DSSpacing.md) {
                Text("Quantity").ds(.callout, color: DSColors.textSecondary)
                DSStepper(value: $quantity, in: 0...9)
            }
            .frame(maxWidth: .infinity)
        }
        .task(id: autoplay) {
            guard autoplay else { return }
            await stageLoop {
                for _ in 1...5 { await stagePause(0.6); quantity += 1; if Task.isCancelled { return } }
                await stagePause(0.8)
                for _ in 1...5 { await stagePause(0.6); quantity -= 1; if Task.isCancelled { return } }
                await stagePause(0.8)
            }
        }
    }
}

private struct RatingStage: View {
    let autoplay: Bool
    @State private var rating: Double = 0

    var body: some View {
        VStack(spacing: DSSpacing.lg) {
            Text("How was your stay?").ds(.title3)
            DSRating(rating: $rating, size: 40)
        }
        .task(id: autoplay) {
            guard autoplay else { return }
            await stageLoop {
                rating = 0
                await stagePause(0.8)
                for i in 1...5 {
                    guard !Task.isCancelled else { return }
                    rating = Double(i)
                    await stagePause(0.5)
                }
                await stagePause(1.6)
            }
        }
    }
}

private struct SegmentedControlStage: View {
    let autoplay: Bool
    @State private var period = "Day"
    private let options = ["Day", "Week", "Month"]

    var body: some View {
        VStack(spacing: DSSpacing.xxl) {
            DSSegmentedControl(selection: $period, options: options)
            DSSegmentedControl(selection: $period, options: options, style: .underline)
        }
        .task(id: autoplay) {
            guard autoplay else { return }
            var i = 0
            await stageLoop {
                await stagePause(1.2)
                i = (i + 1) % options.count
                period = options[i]
            }
        }
    }
}

private struct PageControlStage: View {
    let autoplay: Bool
    @State private var page = 0
    private let titles = ["Welcome", "Personalize", "Stay in sync", "Get started"]

    var body: some View {
        VStack(spacing: DSSpacing.lg) {
            TabView(selection: $page) {
                ForEach(titles.indices, id: \.self) { i in
                    DSCard {
                        Text(titles[i]).ds(.title2)
                            .frame(maxWidth: .infinity, minHeight: 140)
                    }
                    .padding(.horizontal, 1)
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 200)
            DSPageControl(currentPage: $page, numberOfPages: titles.count)
        }
        .task(id: autoplay) {
            guard autoplay else { return }
            await stageLoop {
                await stagePause(1.6)
                withAnimation(DSAnimation.springSmooth) { page = (page + 1) % titles.count }
            }
        }
    }
}

// MARK: - Data display

private struct BadgeStage: View {
    var body: some View {
        VStack(spacing: DSSpacing.xl) {
            HStack(spacing: DSSpacing.sm) {
                DSBadge("New", variant: .filled)
                DSBadge("Active", variant: .soft)
                DSBadge("Beta", variant: .outline)
            }
            HStack(spacing: DSSpacing.sm) {
                DSBadge("Live", color: DSColors.success, variant: .soft)
                DSBadge("Overdue", color: DSColors.error, variant: .soft)
                DSBadge("Pending", color: DSColors.warning, variant: .soft)
            }
            HStack(spacing: DSSpacing.md) {
                DSCountBadge(count: 5)
                DSCountBadge(count: 24)
                DSCountBadge(count: 120)
            }
        }
    }
}

private struct AvatarStage: View {
    var body: some View {
        VStack(spacing: DSSpacing.xl) {
            DSAvatar(name: "Ada Lovelace", size: 96)
            HStack(spacing: DSSpacing.md) {
                DSAvatar(name: "John Doe", size: 48)
                DSAvatar(name: "Jane Smith", size: 48)
                DSAvatar(name: "Bob Marley", size: 48)
            }
        }
    }
}

private struct ListCellStage: View {
    var body: some View {
        DSCard(padding: 0) {
            VStack(spacing: 0) {
                DSListCell(title: "Account", subtitle: "Profile, security") {
                    Image(systemName: "person.circle")
                } action: {}
                DSDivider(inset: DSSpacing.screenHorizontal)
                DSListCell(title: "Notifications") {
                    Image(systemName: "bell")
                } trailing: {
                    DSCountBadge(count: 3)
                } action: {}
                DSDivider(inset: DSSpacing.screenHorizontal)
                DSListCell(title: "Privacy", subtitle: "Data, permissions") {
                    Image(systemName: "lock")
                } action: {}
            }
        }
    }
}

// MARK: - Feedback

private struct EmptyStateStage: View {
    var body: some View {
        DSCard {
            DSEmptyState(
                icon: "tray",
                title: "Inbox zero",
                message: "New messages will show up here.",
                actionTitle: "Compose"
            ) {}
        }
    }
}

private struct ThinkingIndicatorStage: View {
    var body: some View {
        DSThinkingIndicator(
            phrases: ["Reading your notes", "Cross-checking sources", "Drafting a reply"],
            symbol: "sparkles"
        )
    }
}

private struct TypewriterTextStage: View {
    var body: some View {
        DSTypewriterText(
            ["Design at the speed of thought.", "Glass over solid tone.", "No borders. Ever."],
            style: .title2
        )
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
    }
}

private struct ProgressStage: View {
    let autoplay: Bool
    @State private var progress: Double = 0.65

    var body: some View {
        DSCard {
            VStack(spacing: DSSpacing.xl) {
                DSCircularProgress(progress: progress, size: 120)
                DSLinearProgress(progress: progress)
                DSGradientProgress(progress: progress)
                DSStepProgress(currentStep: min(5, Int(progress * 5) + 1), totalSteps: 5)
            }
            .frame(maxWidth: .infinity)
        }
        .task(id: autoplay) {
            guard autoplay else { return }
            await stageLoop {
                progress = 0
                await stagePause(0.8)
                for i in 1...10 {
                    guard !Task.isCancelled else { return }
                    withAnimation(DSAnimation.springSmooth) { progress = Double(i) / 10 }
                    await stagePause(0.45)
                }
                await stagePause(1.2)
            }
        }
    }
}

// MARK: - Motion

private struct MotionStage: View {
    @State private var jiggleTick = 0
    @State private var popInTick = 0

    private let tile = DSSpacing.huge

    var body: some View {
        VStack(spacing: DSSpacing.xl) {
            glass { Image(systemName: "circle.fill").font(.system(size: 28)).foregroundStyle(DSColors.textPrimary) }
                .dsBreathe(.medium)
            glass { Image(systemName: "bell.fill").font(.system(size: 28)).foregroundStyle(DSColors.textPrimary) }
                .dsJiggle(trigger: jiggleTick)
            HStack(spacing: DSSpacing.sm) {
                ForEach(0..<4, id: \.self) { i in
                    Color.clear
                        .frame(height: tile)
                        .dsSurface(.glass, radius: DSRadius.control)
                        .dsPopIn(delay: Double(i) * 0.08)
                }
            }
            .id(popInTick)
            glass { Image(systemName: "sparkles").font(.system(size: 28)).foregroundStyle(DSColors.textPrimary) }
                .dsEdgeSweep(radius: DSRadius.card, isActive: true)
            RoundedRectangle(cornerRadius: DSRadius.card, style: .continuous)
                .fill(DSColors.textPrimary)
                .frame(height: tile)
                .dsHueDrift(isActive: true)
        }
        .task {
            await stageLoop {
                await stagePause(2.0)
                jiggleTick += 1
                await stagePause(2.5)
                popInTick += 1
            }
        }
    }

    private func glass<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        content()
            .frame(maxWidth: .infinity, minHeight: tile)
            .dsSurface(.glass, radius: DSRadius.card)
    }
}
