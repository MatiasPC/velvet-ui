import SwiftUI

// MARK: - Design System Toggle
// An on-brand switch with a knob that springs between states and a track
// that crossfades into the accent color. Every app needs a boolean control —
// this is the themeable, tactile alternative to the stock `Toggle`.

public enum DSToggleSize {
    /// 42×26 track — compact rows, dense forms
    case small
    /// 51×31 track — default, matches the platform switch footprint
    case medium

    var trackWidth: CGFloat {
        switch self {
        case .small:  return 42
        case .medium: return 51
        }
    }

    var trackHeight: CGFloat {
        switch self {
        case .small:  return 26
        case .medium: return 31
        }
    }

    /// Gap between the knob and the track edge
    var inset: CGFloat {
        switch self {
        case .small:  return 2
        case .medium: return 2
        }
    }

    var knobSize: CGFloat {
        trackHeight - inset * 2
    }

    /// Horizontal travel of the knob center between off and on
    var travel: CGFloat {
        (trackWidth - knobSize) / 2 - inset
    }
}

public struct DSToggle: View {
    let label: String?
    @Binding var isOn: Bool
    let size: DSToggleSize
    let onColor: Color?
    let haptic: DSHapticStyle

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @DSThemed private var theme

    /// - Parameter onColor: Track fill while on. Defaults to the theme accent.
    public init(
        _ label: String? = nil,
        isOn: Binding<Bool>,
        size: DSToggleSize = .medium,
        onColor: Color? = nil,
        haptic: DSHapticStyle = .rigid
    ) {
        self.label = label
        self._isOn = isOn
        self.size = size
        self.onColor = onColor
        self.haptic = haptic
    }

    public var body: some View {
        Button(action: toggle) {
            HStack(spacing: DSSpacing.md) {
                if let label {
                    Text(label)
                        .ds(.body)
                    Spacer(minLength: DSSpacing.sm)
                }
                switchTrack
            }
            // The switch keeps its size, but the touch area grows to at least
            // 44 pt (the small track is 26 pt tall) without changing the layout.
            .contentShape(.interaction, DSToggleHitArea())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.5)
        .accessibilityValue(Text(Self.accessibilityValue(isOn: isOn)))
        .accessibilityAddTraits(.isToggle)
    }

    // MARK: - Track + Knob

    private var switchTrack: some View {
        ZStack {
            Capsule()
                .fill(isOn ? (onColor ?? theme.accent) : theme.palette.border)

            Circle()
                .fill(theme.palette.textOnPrimary)
                .frame(width: size.knobSize, height: size.knobSize)
                .dsShadow(.sm)
                .offset(x: DSToggleLogic.knobOffset(isOn: isOn, size: size))
        }
        .frame(width: size.trackWidth, height: size.trackHeight)
        .animation(DSToggleLogic.animation(reduceMotion: reduceMotion), value: isOn)
    }

    static func accessibilityValue(isOn: Bool) -> String { DSToggleLogic.accessibilityValue(isOn: isOn) }

    private func toggle() {
        guard isEnabled else { return }
        DSHapticEngine.shared.fire(haptic)
        isOn.toggle()
    }
}

// MARK: - Logic

/// The switch's rules, kept pure so `DSToggleTests` can pin them without
/// rendering.
enum DSToggleLogic {
    /// Apple's minimum comfortable touch target.
    static let minimumHitTarget: CGFloat = DSSpacing.xxl + DSSpacing.sm

    /// Extra touch reach on each side of a `length`-long edge so the touch
    /// area is at least `minimumHitTarget` along it (none when it already is).
    static func hitSlop(for length: CGFloat) -> CGFloat {
        guard length.isFinite else { return 0 }
        return max(minimumHitTarget - length, 0) / 2
    }

    /// The touch area around a `rect`: the rect itself, grown on each axis
    /// that is shorter than `minimumHitTarget`.
    static func hitRect(around rect: CGRect) -> CGRect {
        rect.insetBy(dx: -hitSlop(for: rect.width), dy: -hitSlop(for: rect.height))
    }

    /// Horizontal offset of the knob's centre from the track's centre:
    /// flush against the right inset when on, the left inset when off.
    static func knobOffset(isOn: Bool, size: DSToggleSize) -> CGFloat {
        isOn ? size.travel : -size.travel
    }

    /// The knob springs across; under Reduce Motion it eases without overshoot.
    static func animation(reduceMotion: Bool) -> Animation {
        reduceMotion ? DSAnimation.fast : DSAnimation.springSnappy
    }

    static func accessibilityValue(isOn: Bool) -> String { isOn ? "On" : "Off" }
}

/// The toggle's touch area: its own bounds, grown to at least 44 pt on each
/// axis around the same centre.
struct DSToggleHitArea: Shape {
    func path(in rect: CGRect) -> Path {
        Path(DSToggleLogic.hitRect(around: rect))
    }
}

// MARK: - Preview

#Preview("Light") {
    TogglePreview()
        .padding(DSSpacing.xl)
        .background(DSColors.backgroundPrimary)
}

#Preview("Dark") {
    TogglePreview()
        .padding(DSSpacing.xl)
        .background(DSColors.backgroundPrimary)
        .preferredColorScheme(.dark)
}

private struct TogglePreview: View {
    @State private var wifi = true
    @State private var bluetooth = false
    @State private var airplane = false
    @State private var compact = true

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.lg) {
            DSToggle("Wi-Fi", isOn: $wifi)
            DSToggle("Bluetooth", isOn: $bluetooth, onColor: DSColors.secondary)
            DSToggle("Airplane Mode", isOn: $airplane)
                .disabled(true)

            Divider()

            HStack(spacing: DSSpacing.xl) {
                DSToggle(isOn: $compact, size: .small)
                DSToggle(isOn: $wifi)
                DSToggle(isOn: $bluetooth, onColor: DSColors.success)
            }
        }
    }
}
