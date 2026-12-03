import SwiftUI

// MARK: - Design System Button
// Professional buttons with consistent sizing, haptics, and smooth press animations.
// Supports multiple variants for different use cases.

public enum DSButtonVariant {
    /// Filled with primary color — main CTAs
    case primary
    /// Filled with secondary color — supporting actions
    case secondary
    /// Outlined with border — alternative actions
    case outline
    /// No background — tertiary/text actions
    case ghost
    /// Red filled — destructive actions
    case destructive
}

public enum DSButtonSize {
    /// 36pt height — compact contexts
    case small
    /// 44pt height — default
    case medium
    /// 52pt height — prominent CTAs
    case large

    var height: CGFloat {
        switch self {
        case .small: return 36
        case .medium: return 44
        case .large: return 52
        }
    }

    var textStyle: DSTextStyle {
        switch self {
        case .small: return .buttonSmall
        case .medium: return .button
        case .large: return .button
        }
    }

    var horizontalPadding: CGFloat {
        switch self {
        case .small: return DSSpacing.sm
        case .medium: return DSSpacing.lg
        case .large: return DSSpacing.xl
        }
    }

    /// Pills stay pills; medium and large buttons are concentric with their
    /// container (a card, a sheet, the screen corners), never under 12.
    var corner: DSCorner {
        switch self {
        case .small: return .chip
        case .medium, .large: return .control
        }
    }
}

// MARK: - State

/// What a `DSButton` shows and announces for a combination of `isLoading` and
/// the environment's `isEnabled`. Pure, so `DSButtonTests` can pin it without
/// rendering anything.
struct DSButtonAppearance: Equatable {
    /// The button's own `isLoading` parameter.
    let isLoading: Bool
    /// `@Environment(\.isEnabled)`: `false` under a caller's `.disabled(true)`.
    let isEnabled: Bool

    /// Opacity of the whole button while it loads (a spinner on a slightly faded fill).
    static let loadingOpacity: Double = 0.8
    /// Opacity of a disabled button: clearly unavailable, still legible.
    static let disabledOpacity: Double = 0.5
    /// What VoiceOver reads after the title while the button loads.
    static let loadingValue = "Loading"

    /// The spinner replaces the title and icon while loading.
    var showsSpinner: Bool { isLoading }

    /// The title and icon stay laid out under the spinner, only drawn clear, so
    /// the button keeps its width (and VoiceOver keeps the title) while it loads.
    var showsContent: Bool { !isLoading }

    /// A tap runs the action only when the button is enabled and not loading.
    var acceptsTaps: Bool { isEnabled && !isLoading }

    /// Disabled wins over loading: it's the dimmer of the two.
    var opacity: Double {
        if !isEnabled { return Self.disabledOpacity }
        return isLoading ? Self.loadingOpacity : 1
    }

    /// The accessibility value, read after the title ("Pay, Loading").
    var accessibilityValue: String { isLoading ? Self.loadingValue : "" }
}

// MARK: - DSButton

public struct DSButton: View {
    let title: String
    let variant: DSButtonVariant
    let size: DSButtonSize
    let icon: String?
    let iconPosition: IconPosition
    let isFullWidth: Bool
    let isLoading: Bool
    let haptic: DSHapticStyle
    let action: () -> Void

    @DSThemed private var theme
    @Environment(\.isEnabled) private var isEnabled

    public enum IconPosition {
        case leading, trailing
    }

    public init(
        _ title: String,
        variant: DSButtonVariant = .primary,
        size: DSButtonSize = .medium,
        icon: String? = nil,
        iconPosition: IconPosition = .leading,
        isFullWidth: Bool = false,
        isLoading: Bool = false,
        haptic: DSHapticStyle = .medium,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.variant = variant
        self.size = size
        self.icon = icon
        self.iconPosition = iconPosition
        self.isFullWidth = isFullWidth
        self.isLoading = isLoading
        self.haptic = haptic
        self.action = action
    }

    private var appearance: DSButtonAppearance {
        DSButtonAppearance(isLoading: isLoading, isEnabled: isEnabled)
    }

    public var body: some View {
        let state = appearance
        Button {
            guard state.acceptsTaps else { return }
            DSHapticEngine.shared.fire(haptic)
            action()
        } label: {
            content
                // Clear, not removed: the title keeps the button's width while
                // the spinner sits on top, and VoiceOver still reads it.
                .foregroundStyle(state.showsContent ? foregroundColor : Color.clear)
                .overlay {
                    if state.showsSpinner {
                        ProgressView()
                            .controlSize(.small)
                            .tint(foregroundColor)
                            .accessibilityHidden(true)
                    }
                }
                .frame(maxWidth: isFullWidth ? .infinity : nil)
                // The size's height is a minimum: with a larger text size the
                // label grows and the button grows around it.
                .padding(.vertical, DSSpacing.xs)
                .frame(minHeight: size.height)
                .padding(.horizontal, size.horizontalPadding)
                .background(backgroundColor)
                .clipShape(size.corner.shape)
                .overlay(
                    size.corner.shape
                        .stroke(borderColor, lineWidth: variant == .outline ? 1.5 : 0)
                )
                // The whole shape takes the tap, including a ghost's clear fill.
                .contentShape(size.corner.shape)
                .opacity(state.opacity)
        }
        .buttonStyle(DSButtonPressStyle())
        .disabled(isLoading)
        .accessibilityValue(state.accessibilityValue)
    }

    // MARK: - Content

    private var content: some View {
        HStack(spacing: DSSpacing.xs) {
            if let icon, iconPosition == .leading {
                iconView(icon)
            }

            Text(title)
                .dsFont(size.textStyle)
                .multilineTextAlignment(.center)

            if let icon, iconPosition == .trailing {
                iconView(icon)
            }
        }
    }

    /// Scales with the title (same Dynamic Type style), a step smaller.
    private func iconView(_ name: String) -> some View {
        Image(systemName: name)
            .dsFont(size.textStyle)
            .imageScale(.small)
            .accessibilityHidden(true)
    }

    // MARK: - Computed Colors

    private var backgroundColor: Color {
        switch variant {
        case .primary:     return theme.accent
        case .secondary:   return theme.palette.secondary
        case .outline:     return .clear
        case .ghost:       return .clear
        case .destructive: return theme.palette.error
        }
    }

    private var foregroundColor: Color {
        switch variant {
        case .primary:     return theme.onAccent
        case .secondary:   return theme.palette.textOnPrimary
        case .outline:     return theme.ink
        case .ghost:       return theme.ink
        case .destructive: return theme.palette.textOnPrimary
        }
    }

    private var borderColor: Color {
        switch variant {
        case .outline: return theme.ink
        default:       return .clear
        }
    }
}

// MARK: - Press Style

/// Press feedback as a `ButtonStyle`, so a touch that turns into a scroll inside
/// a `ScrollView` releases the button instead of leaving it scaled down, and the
/// press never competes with the scroll for the touch.
private struct DSButtonPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? DSPress.scale : 1)
            .animation(DSPress.animation, value: configuration.isPressed)
    }
}

// MARK: - Icon-Only Button

public struct DSIconButton: View {
    let icon: String
    let size: CGFloat
    let color: Color?
    let haptic: DSHapticStyle
    let accessibilityLabel: String?
    let action: () -> Void

    @State private var isPressed = false
    @DSThemed private var theme

    /// - Parameters:
    ///   - color: Icon tint. Defaults to the theme's primary text color.
    ///   - accessibilityLabel: What VoiceOver reads, e.g. "Share". An icon-only button
    ///     has no visible text, so pass one; when nil, VoiceOver falls back to the
    ///     SF Symbol's built-in description, which is often missing or vague.
    public init(
        icon: String,
        size: CGFloat = 44,
        color: Color? = nil,
        haptic: DSHapticStyle = .light,
        accessibilityLabel: String? = nil,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.size = size
        self.color = color
        self.haptic = haptic
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View {
        if let accessibilityLabel {
            button.accessibilityLabel(accessibilityLabel)
        } else {
            button
        }
    }

    private var button: some View {
        Button {
            DSHapticEngine.shared.fire(haptic)
            action()
        } label: {
            Image(systemName: icon)
                .font(.system(size: size * 0.4, weight: .medium))
                .foregroundStyle(color ?? theme.palette.textPrimary)
                .frame(width: size, height: size)
                .contentShape(Rectangle())
                .scaleEffect(isPressed ? DSPress.iconScale : 1.0)
                .animation(DSPress.animation, value: isPressed)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in isPressed = true }
                .onEnded { _ in isPressed = false }
        )
    }
}

// MARK: - Preview

#if DEBUG
private struct DSButtonPreviewHost: View {
    @State private var theme = DSTheme()
    @State private var isPaying = false

    var body: some View {
        ScrollView {
            VStack(spacing: DSSpacing.md) {
                DSPreviewThemeDots(theme: theme)

                DSButton("Pay $24.00", size: .large, isFullWidth: true, isLoading: isPaying) {
                    isPaying = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.5))
                        isPaying = false
                    }
                }
                DSButton("Save for later", variant: .secondary, icon: "bookmark", isFullWidth: true) { }
                DSButton("Add a note", variant: .outline, isFullWidth: true) { }
                HStack(spacing: DSSpacing.sm) {
                    DSButton("Cancel", variant: .ghost) { }
                    DSButton("Delete", variant: .destructive, icon: "trash") { }
                    DSButton("Sending", size: .small, isLoading: true) { }
                }
                DSButton("Unavailable", isFullWidth: true) { }
                    .disabled(true)
            }
            .dsScreenPadding()
            .padding(.vertical, DSSpacing.xl)
        }
        .dsBackdrop()
        .dsTheme(theme)
    }
}

#Preview("Button — Light") {
    DSButtonPreviewHost().preferredColorScheme(.light)
}

#Preview("Button — Dark") {
    DSButtonPreviewHost().preferredColorScheme(.dark)
}
#endif
