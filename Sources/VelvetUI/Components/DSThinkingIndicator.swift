import SwiftUI

// MARK: - Design System Thinking Indicator
// The "the assistant is working" state: a symbol that carries the motion and a
// phrase that carries the meaning. Built for AI / background-processing states
// where a plain spinner reads as frozen and a progress bar would be a lie —
// there is no fraction to report, only that something is still happening.
//
// The symbol leans on the platform's own SF Symbol effects (breathing layers,
// iterating variable color) rather than a hand-rolled animation loop, so it
// stays in sync with the rest of the system's "processing" language. The
// phrase cycles on a wall-clock schedule (`TimelineView(.periodic)`) and
// assembles itself letter by letter with `DSAnimation.stagger(index:)` — the
// same cadence `dsStaggerIn` uses for list rows, here applied to characters.
//
// Technique inspired by: open-swiftui-animations/AIThinkingAnimations

// MARK: - Metrics

/// Layout constants, all expressed in terms of existing tokens — nothing raw.
private enum Metrics {
    /// Gap between the symbol and the phrase. `DSSpacing.xs` — the token used
    /// everywhere else for compact spacing between two related elements.
    static let iconGap: CGFloat = DSSpacing.xs
    /// How far a letter rises into place as it fades in. `DSSpacing.xxs` — the
    /// smallest spacing step; enough to read as motion, too small to jitter.
    static let letterRise: CGFloat = DSSpacing.xxs
}

// MARK: - DSThinkingIndicator

public struct DSThinkingIndicator: View {
    let phrases: [String]
    let symbol: String
    let interval: TimeInterval
    let tint: Color?

    @State private var startDate = Date()
    @DSThemed private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// - Parameters:
    ///   - phrases: Cycled in order, looping. A single phrase disables cycling
    ///     but still renders (and still assembles once on appear).
    ///   - symbol: SF Symbol name for the leading animated glyph.
    ///   - interval: Seconds each phrase stays on screen before the next one assembles.
    ///   - tint: Letter color. Defaults to `theme.ink`. The symbol always uses the
    ///     theme accent regardless of this value — it is decorative, not textual.
    public init(
        phrases: [String] = ["Thinking", "Weighing options", "Almost there"],
        symbol: String = "sparkles",
        interval: TimeInterval = 2.6,
        tint: Color? = nil
    ) {
        self.phrases = phrases
        self.symbol = symbol
        self.interval = interval
        self.tint = tint
    }

    private var letterColor: Color { tint ?? theme.ink }


    public var body: some View {
        if let cadence = DSThinkingSchedule.cadence(interval: interval, phraseCount: phrases.count) {
            TimelineView(.periodic(from: startDate, by: cadence)) { context in
                row(index: DSThinkingSchedule.phraseIndex(
                    at: context.date.timeIntervalSince(startDate),
                    cadence: cadence,
                    phraseCount: phrases.count
                ))
            }
        } else {
            // One phrase, or an interval that can't drive a schedule (zero,
            // negative, NaN, infinite): nothing cycles, so no timeline ticks.
            row(index: 0)
        }
    }

    private func row(index: Int) -> some View {
        let phrase = phrases.indices.contains(index) ? phrases[index] : ""
        return HStack(spacing: Metrics.iconGap) {
            symbolView
            phraseView(phrase, index: index)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(phrase)
        .accessibilityAddTraits(.updatesFrequently)
    }

    // MARK: Symbol

    private var symbolView: some View {
        Image(systemName: symbol)
            .dsFont(.footnote)
            .foregroundStyle(theme.accent)
            .symbolEffect(.breathe.byLayer, isActive: !reduceMotion)
            .symbolEffect(.variableColor.iterative, isActive: !reduceMotion)
            .accessibilityHidden(true)
    }

    // MARK: Phrase

    @ViewBuilder
    private func phraseView(_ phrase: String, index: Int) -> some View {
        ZStack(alignment: .leading) {
            // Sizer: every phrase stacked invisibly, so the row reserves the width
            // of the widest one and nothing around it shifts as they cycle.
            // Measuring all of them beats picking the longest by character count —
            // "Wow" is wider than "iiiiii", so a count-based guess under-reserves.
            ForEach(Array(phrases.enumerated()), id: \.offset) { _, candidate in
                Text(candidate)
                    .dsTextStyle(.footnote)
                    .opacity(0)
                    .accessibilityHidden(true)
            }

            Group {
                if reduceMotion {
                    // Cycling is information, not decoration: it keeps happening,
                    // just as a plain cross-fade instead of a per-letter assembly.
                    Text(phrase)
                        .dsTextStyle(.footnote, color: letterColor)
                        .id(index)
                        .transition(.opacity)
                } else {
                    HStack(spacing: 0) {
                        ForEach(Array(phrase.enumerated()), id: \.offset) { offset, character in
                            DSThinkingLetter(character: character, index: offset, color: letterColor)
                        }
                    }
                    .id(index)
                }
            }
            .animation(reduceMotion ? DSAnimation.fast : nil, value: index)
        }
    }
}

// MARK: - Schedule

/// When each phrase shows, as pure arithmetic so it can be tested without a
/// `TimelineView`. The timeline ticks at `cadence`, and the index is derived
/// from that same cadence, so a tick never lands between two phrases and a
/// very short interval can't skip one.
enum DSThinkingSchedule {
    /// The shortest time a phrase stays up. Below this the letters can't
    /// finish assembling and the timeline would tick faster than it can draw.
    static let minimumInterval: TimeInterval = 0.1

    /// Seconds between phrase changes, or `nil` when nothing should cycle:
    /// fewer than two phrases, or an interval that isn't a positive, finite
    /// number. Positive intervals shorter than `minimumInterval` are raised to it.
    static func cadence(interval: TimeInterval, phraseCount: Int) -> TimeInterval? {
        guard phraseCount > 1, interval.isFinite, interval > 0 else { return nil }
        return max(interval, minimumInterval)
    }

    /// Which phrase shows `elapsed` seconds after the indicator appeared.
    /// Loops through `0..<phraseCount`; time before the start counts as zero.
    static func phraseIndex(at elapsed: TimeInterval, cadence: TimeInterval, phraseCount: Int) -> Int {
        guard phraseCount > 1, cadence.isFinite, cadence > 0 else { return 0 }
        let steps = (max(0, elapsed) / cadence).rounded(.down)
        guard steps.isFinite else { return 0 }
        return Int(steps.truncatingRemainder(dividingBy: Double(phraseCount)))
    }
}

// MARK: - Letter

/// One character of a cycling phrase, fading and rising into place on its own
/// staggered delay. A fresh `DSThinkingLetter` is mounted every time the parent
/// phrase's `.id(index)` changes, so `onAppear` — and the stagger — fires again
/// for every cycle, not just the first.
private struct DSThinkingLetter: View {
    let character: Character
    let index: Int
    let color: Color

    @State private var isVisible = false

    var body: some View {
        Text(String(character))
            .dsTextStyle(.footnote, color: color)
            .opacity(isVisible ? 1 : 0)
            .offset(y: isVisible ? 0 : Metrics.letterRise)
            .onAppear {
                withAnimation(DSAnimation.stagger(index: index)) {
                    isVisible = true
                }
            }
    }
}

// MARK: - Preview

#if DEBUG
private struct DSThinkingIndicatorPreviewHost: View {
    @State private var theme = DSTheme()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.lg) {
                DSPreviewThemeDots(theme: theme)

                DSCard {
                    DSThinkingIndicator()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                DSCard {
                    DSThinkingIndicator(
                        phrases: ["Reading your notes", "Cross-checking sources", "Drafting a reply"],
                        symbol: "brain",
                        interval: 2.0
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .dsScreenPadding()
            .padding(.vertical, DSSpacing.xl)
        }
        .dsBackdrop()
        .dsTheme(theme)
    }
}

#Preview("Thinking — Light") {
    DSThinkingIndicatorPreviewHost().preferredColorScheme(.light)
}

#Preview("Thinking — Dark") {
    DSThinkingIndicatorPreviewHost().preferredColorScheme(.dark)
}
#endif
