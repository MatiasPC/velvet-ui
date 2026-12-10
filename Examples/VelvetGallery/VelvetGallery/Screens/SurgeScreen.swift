import SwiftUI
import VelvetUI

/// `dsSurge` presets, a custom curve and `DSHoldToConfirm(surge:)`. Haptics
/// only play on a physical iPhone — the simulator shows the light alone.
///
/// The gallery is neutral by design, but a surge is about light, so this
/// screen carries the Sunset style for its demos.
struct SurgeScreen: View {
    @State private var theme = DSTheme(style: .sunset)
    @State private var plays: [String: Int] = [:]
    @State private var holdAttempt = 0
    @State private var confirmations = 0
    @State private var step = 0

    var body: some View {
        GalleryScreen(title: "Surge", caption: "Deep haptics and light, on one curve") {
            LabeledExample("dsSurge — rise, fall, charge · tap an orb") {
                SurgePresetRow(plays: $plays)
                    .padding(.vertical, DSSpacing.xxxl)
            }

            LabeledExample("Onboarding — rise on every step") {
                VStack(spacing: DSSpacing.xl) {
                    SurgeOrb(symbol: SurgeSamples.stepSymbols[step % SurgeSamples.stepSymbols.count], large: true)
                        .dsSurge(.rise, trigger: step)
                        .padding(.vertical, DSSpacing.xxl)
                    DSButton(step == 0 ? "Begin" : "Next step", variant: .primary, size: .small) {
                        withAnimation(DSAnimation.springSmooth) { step += 1 }
                    }
                }
                .frame(maxWidth: .infinity)
            }

            LabeledExample("Custom curve — two beats and an exhale") {
                HStack {
                    SurgeOrb(symbol: "heart.fill")
                        .dsSurge(SurgeSamples.heartbeat, trigger: plays["heartbeat", default: 0])
                    Spacer()
                    DSButton("Play", variant: .secondary, size: .small) {
                        plays["heartbeat", default: 0] += 1
                    }
                }
                .padding(DSSpacing.xxl)
            }

            LabeledExample("DSHoldToConfirm(surge:) — hold, or let go early") {
                VStack(spacing: DSSpacing.lg) {
                    DSHoldToConfirm("Hold to begin", icon: "sparkles", confirmedLabel: "Let's go", surge: .charge) {
                        confirmations += 1
                    }
                    .id(holdAttempt)
                    .padding(.vertical, DSSpacing.xl)

                    HStack {
                        Text("Confirmed \(confirmations)×").ds(.caption1, color: DSColors.textSecondary)
                        Spacer()
                        DSButton("Reset", variant: .ghost, size: .small) { holdAttempt += 1 }
                    }
                }
            }

            Text("Haptics need a physical iPhone. Reduce Motion keeps a shorter haptic and a halo fade; motes are dropped.")
                .ds(.caption1, color: DSColors.textTertiary)
        }
        .dsTheme(theme)
    }
}

/// Chrome-free recording stage: the three presets and a surge hold. With
/// autoplay, the presets play in turn.
struct SurgeStage: View {
    let autoplay: Bool
    @State private var plays: [String: Int] = [:]
    @State private var holdAttempt = 0

    var body: some View {
        VStack(spacing: DSSpacing.massive) {
            SurgePresetRow(plays: $plays)
            DSHoldToConfirm("Hold to begin", icon: "sparkles", confirmedLabel: "Let's go", surge: .charge) {}
                .id(holdAttempt)
        }
        .dsScreenPadding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: autoplay) {
            guard autoplay else { return }
            await stageLoop {
                for name in ["rise", "fall", "charge"] {
                    plays[name, default: 0] += 1
                    await stagePause(3.4)
                }
            }
        }
    }
}

// MARK: - Shared pieces

private enum SurgeSamples {
    static let stepSymbols = ["sparkles", "wand.and.stars", "moon.stars.fill", "sun.max.fill"]

    /// A custom envelope: two heartbeats and a long exhale.
    static let heartbeat = DSSurgeCurve(
        keyframes: [
            .init(0, 0), .init(0.08, 0.9), .init(0.18, 0.15),
            .init(0.26, 1), .init(0.4, 0.2), .init(1, 0)
        ],
        duration: 1.8,
        sharpness: 0.18
    )
}

/// The three presets as tappable orbs. The orb itself is the button: one
/// obvious target, and the surge plays right where the finger is.
private struct SurgePresetRow: View {
    @Binding var plays: [String: Int]

    private static let presets: [(name: String, curve: DSSurgeCurve, symbol: String)] = [
        ("rise", .rise, "arrow.up"), ("fall", .fall, "arrow.down"), ("charge", .charge, "bolt.fill")
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Self.presets, id: \.name) { preset in
                Button {
                    plays[preset.name, default: 0] += 1
                } label: {
                    SurgeOrb(symbol: preset.symbol)
                        .dsSurge(preset.curve, trigger: plays[preset.name, default: 0])
                }
                .buttonStyle(SurgeOrbPressStyle())
                .accessibilityLabel(preset.name)
                .accessibilityHint("Plays the \(preset.name) surge")
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct SurgeOrb: View {
    let symbol: String
    var large = false
    @DSThemed private var theme

    var body: some View {
        let size = large ? DSSpacing.massive + DSSpacing.lg : DSSpacing.huge + DSSpacing.xs
        Image(systemName: symbol)
            .dsTextStyle(large ? .largeTitle : .title3, color: theme.onAccent)
            .contentTransition(.symbolEffect(.replace))
            .frame(width: size, height: size)
            .background(Circle().fill(theme.accent))
            .dsShadow(.md)
    }
}

/// Velvet press feedback for a plain tappable orb.
private struct SurgeOrbPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? DSPress.scale : 1)
            .animation(DSPress.animation, value: configuration.isPressed)
    }
}
