import SwiftUI

// MARK: - Design System Toast / Snackbar
// Non-intrusive feedback notifications.

public enum DSToastType {
    case success
    case error
    case warning
    case info

    var icon: String {
        switch self {
        case .success: return "checkmark.circle.fill"
        case .error:   return "xmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .info:    return "info.circle.fill"
        }
    }

    func color(in palette: DSColorPalette) -> Color {
        switch self {
        case .success: return palette.success
        case .error:   return palette.error
        case .warning: return palette.warning
        case .info:    return palette.info
        }
    }

    var accessibilityName: String {
        switch self {
        case .success: return "Success"
        case .error:   return "Error"
        case .warning: return "Warning"
        case .info:    return "Info"
        }
    }

    var haptic: DSHapticStyle {
        switch self {
        case .success: return .success
        case .error:   return .error
        case .warning: return .warning
        case .info:    return .light
        }
    }
}

public struct DSToast: View {
    /// Concentric with the screen corners it floats near, never under 12.
    static let corner: DSCorner = .control
    let message: String
    let type: DSToastType
    let actionTitle: String?
    let action: (@MainActor () -> Void)?

    @DSThemed private var theme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// The banner. Pass `actionTitle` and `action` for a trailing button such as
    /// "Undo"; the bare banner only runs `action`, so dismiss it yourself.
    public init(
        _ message: String,
        type: DSToastType = .info,
        actionTitle: String? = nil,
        action: (@MainActor () -> Void)? = nil
    ) {
        self.message = message
        self.type = type
        self.actionTitle = actionTitle
        self.action = action
    }

    /// The button's title when there is both a non-empty title and an action.
    private var visibleActionTitle: String? {
        DSToastActionLogic.visibleActionTitle(actionTitle, hasAction: action != nil)
    }

    public var body: some View {
        HStack(spacing: DSSpacing.sm) {
            Image(systemName: type.icon)
                .foregroundStyle(type.color(in: theme.palette))
                .font(.system(size: 18, weight: .semibold))
                .accessibilityHidden(true)

            Text(message)
                .ds(.callout)

            Spacer()

            if let title = visibleActionTitle {
                actionButton(title)
            }
        }
        .padding(.horizontal, DSSpacing.md)
        .padding(.vertical, DSSpacing.sm)
        .background(
            reduceTransparency
                ? AnyShapeStyle(theme.palette.backgroundElevated)
                : AnyShapeStyle(.ultraThinMaterial)
        )
        .clipShape(Self.corner.shape)
        .dsShadow(.lg)
        .padding(.horizontal, DSSpacing.screenHorizontal)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Self.accessibilityLabel(message: message, type: type))
        .modifier(DSToastActionAccessibility(title: visibleActionTitle, perform: performAction))
        .onAppear {
            AccessibilityNotification.Announcement(Self.accessibilityLabel(message: message, type: type)).post()
        }
    }

    static func accessibilityLabel(message: String, type: DSToastType) -> String {
        "\(type.accessibilityName): \(message)"
    }

    // MARK: Action

    /// A text button in the theme's ink, at the trailing edge. It keeps the
    /// banner's height and reaches 44 pt of touch area through its content shape.
    private func actionButton(_ title: String) -> some View {
        Button(action: performAction) {
            Text(title)
                .ds(.buttonSmall, color: theme.ink)
                .padding(.horizontal, DSSpacing.xs)
                .frame(minHeight: DSSpacing.xl)
                .contentShape(.interaction, DSToastActionHitArea())
        }
        .buttonStyle(DSPressButtonStyle())
    }

    private func performAction() {
        guard let action else { return }
        DSHapticEngine.shared.fire(.light)
        action()
    }
}

/// The banner's action rules, kept here (not in the presenter) so `DSToast.swift`
/// compiles on its own when copied with `DSEmptyState`.
enum DSToastActionLogic {
    /// The title to show on the action button, trimmed, or `nil` when there is
    /// no action to run or the title is empty or only whitespace.
    static func visibleActionTitle(_ title: String?, hasAction: Bool) -> String? {
        guard hasAction, let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed
    }

    /// The touch area of the action button: its bounds, grown on each axis that
    /// is shorter than 44 pt, around the same centre.
    static let actionMinimumHitTarget: CGFloat = DSSpacing.xxl + DSSpacing.sm

    static func actionHitRect(around rect: CGRect) -> CGRect {
        func slop(_ length: CGFloat) -> CGFloat {
            length.isFinite ? max(actionMinimumHitTarget - length, 0) / 2 : 0
        }
        return rect.insetBy(dx: -slop(rect.width), dy: -slop(rect.height))
    }
}

/// The action button's touch area: at least 44 pt on each axis.
struct DSToastActionHitArea: Shape {
    func path(in rect: CGRect) -> Path {
        Path(DSToastActionLogic.actionHitRect(around: rect))
    }
}

/// The banner is one VoiceOver element, so its button is offered as a named
/// action ("Undo") in the actions rotor instead of a separate stop.
private struct DSToastActionAccessibility: ViewModifier {
    let title: String?
    let perform: @MainActor () -> Void

    func body(content: Content) -> some View {
        if let title {
            content.accessibilityAction(named: Text(title)) { perform() }
        } else {
            content
        }
    }
}

// MARK: - Empty State

public struct DSEmptyState: View {
    let icon: String
    let title: String
    let message: String
    let actionTitle: String?
    let action: (() -> Void)?

    @DSThemed private var theme

    public init(
        icon: String,
        title: String,
        message: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: DSSpacing.lg) {
            Image(systemName: icon)
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(theme.palette.textTertiary)

            VStack(spacing: DSSpacing.xs) {
                Text(title)
                    .ds(.title2)

                Text(message)
                    .ds(.callout, color: theme.palette.textSecondary)
                    .multilineTextAlignment(.center)
            }

            if let actionTitle, let action {
                DSButton(actionTitle, variant: .primary, action: action)
            }
        }
        .padding(DSSpacing.xxl)
    }
}
