import SwiftUI

// MARK: - Design System Surge
// A deep haptic swell and a field of light that rise and fall together — the
// premium-onboarding "something is starting" moment, felt as much as seen.
//
// One curve drives both senses (`DSSurgeCurve`): its intensity becomes the
// Core Haptics intensity control *and* the motes' density, speed and size and
// the halo's glow. `.dsSurge(_:trigger:)` plays a whole curve whenever
// `trigger` changes; `DSHoldToConfirm(surge:)` lets a held finger drive it.
//
// Accessibility. Reduce Motion keeps the haptic but shortens it, drops the
// motes and the swell, and leaves only the halo fading in and out. Reduce
// Transparency drops the motes. An inactive scene draws nothing. On hardware
// without haptics (simulator, most Macs and iPads) the visuals run alone.

// MARK: - Metrics

private enum Metrics {
    /// Under Reduce Motion a surge keeps its shape but runs this much of its
    /// duration: the haptic stays, it just asks for less time.
    static let reducedDurationScale: Double = 0.6
    /// How much `dsSurge` swells its content at full intensity.
    static let contentSwell: CGFloat = 0.04
}

// MARK: - dsSurge

public extension View {
    /// Plays a surge — a deep haptic swell and a field of light, in sync —
    /// every time `trigger` changes. Nothing plays on first appearance.
    ///
    ///     Image(systemName: "sparkles")
    ///         .dsTextStyle(.largeTitle, color: theme.onAccent)
    ///         .padding(DSSpacing.lg)
    ///         .background(Circle().fill(theme.accent))
    ///         .dsSurge(.rise, trigger: step)
    ///
    /// Motes gather to the view's outline as a capsule: a circle for square
    /// content, a pill for wide content.
    ///
    /// - Parameters:
    ///   - curve: The envelope. `.rise` (default), `.fall`, `.charge`, or your own.
    ///   - trigger: Any equatable value; each change plays the curve from the start.
    ///   - tint: One color for halo and motes. Defaults to the theme accent and ink.
    func dsSurge<Trigger: Equatable>(
        _ curve: DSSurgeCurve = .rise,
        trigger: Trigger,
        tint: Color? = nil
    ) -> some View {
        modifier(DSSurgeModifier(curve: curve, trigger: trigger, tint: tint))
    }
}

private struct DSSurgeModifier<Trigger: Equatable>: ViewModifier {
    let curve: DSSurgeCurve
    let trigger: Trigger
    let tint: Color?

    @State private var driver = DSSurgeDriver()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(reduceMotion ? 1 : 1 + Metrics.contentSwell * CGFloat(driver.visualIntensity))
            .background {
                DSSurgeLayer(driver: driver, tint: tint)
                    .padding(-DSSurgeLayer.margin)
            }
            .onAppear { DSCoreHaptics.shared.prepare() }
            .onChange(of: trigger) { _, _ in
                driver.play(dsSurgePlayedCurve(curve, reduceMotion: reduceMotion),
                            at: Date.now.timeIntervalSinceReferenceDate)
            }
            .onDisappear { driver.cancel() }
    }
}

/// The curve actually played, given the Reduce Motion setting.
func dsSurgePlayedCurve(_ curve: DSSurgeCurve, reduceMotion: Bool) -> DSSurgeCurve {
    reduceMotion ? curve.withDuration(curve.duration * Metrics.reducedDurationScale) : curve
}

// MARK: - Preview

#if DEBUG
private struct DSSurgePreviewHost: View {
    @State private var theme = DSTheme()
    @State private var plays = [0, 0, 0]

    var body: some View {
        VStack(spacing: DSSpacing.xxxl) {
            DSPreviewThemeDots(theme: theme)

            HStack(spacing: 0) {
                ForEach(Array(DSSurgeCurve.presets.enumerated()), id: \.offset) { index, preset in
                    // The orb is the button — no label under it to compete.
                    Button { plays[index] += 1 } label: {
                        Circle()
                            .fill(theme.style.accent)
                            .frame(width: DSSpacing.huge, height: DSSpacing.huge)
                            .dsSurge(preset.curve, trigger: plays[index])
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(preset.name)
                    .frame(maxWidth: .infinity)
                }
            }

            DSHoldToConfirm("Hold to begin", icon: "sparkles", surge: .charge) {}
        }
        .dsScreenPadding()
        .padding(.vertical, DSSpacing.massive)
        .frame(maxHeight: .infinity)
        .dsBackdrop()
        .dsTheme(theme)
    }
}

#Preview("Surge — Light") {
    DSSurgePreviewHost().preferredColorScheme(.light)
}

#Preview("Surge — Dark") {
    DSSurgePreviewHost().preferredColorScheme(.dark)
}
#endif
