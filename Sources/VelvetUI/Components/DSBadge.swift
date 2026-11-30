import SwiftUI

// MARK: - Design System Badge & Tag
// Compact labels for status, categories, and counts.

// MARK: - Pure logic

/// The parts of `DSBadge`, `DSCountBadge` and `DSAvatar` that don't need a view.
/// Internal and unit-tested.
enum DSBadgeLogic {

    /// Largest count shown as a number; anything above reads `overflowText`.
    static let maxShownCount = 99

    /// What a count badge shows past `maxShownCount`.
    static let overflowText = "\(maxShownCount)+"

    /// Largest Dynamic Type size a count badge follows. It decorates icons and tab items that
    /// keep a fixed size, so past this it would bury the thing it labels.
    static var countBadgeLargestTypeSize: DynamicTypeSize { .xxxLarge }

    /// The count badge's text: `nil` (no badge) at 0 or below, the number up to 99, then "99+".
    static func countText(_ count: Int) -> String? {
        guard count > 0 else { return nil }
        return count > maxShownCount ? overflowText : "\(count)"
    }

    /// Initials for an avatar: the first letter (or digit) of the first and last words that
    /// start with one, upper-cased. "Ada Lovelace" → "AL", "grace" → "G",
    /// "Ada Lovelace (she/her)" → "AL", "🦊 Fox" → "F". Empty when nothing qualifies.
    static func initials(for name: String) -> String {
        let words = name
            .split(whereSeparator: { $0.isWhitespace })
            .compactMap { word -> Character? in
                guard let first = word.first, first.isLetter || first.isNumber else { return nil }
                return first
            }
        guard let first = words.first else { return "" }
        let letters = words.count > 1 ? [first, words[words.count - 1]] : [first]
        // One character each, even where upper-casing expands it ("ß" → "SS").
        return letters.map { String(String($0).uppercased().prefix(1)) }.joined()
    }

    /// The avatar's VoiceOver name: the trimmed name, or `nil` (hidden) when it's blank.
    static func accessibilityLabel(for name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// A drawable diameter: NaN, infinite and negative sizes become 0.
    static func avatarSize(_ size: CGFloat) -> CGFloat {
        size.isFinite ? max(size, 0) : 0
    }
}

// MARK: - Badge

public enum DSBadgeVariant {
    case filled
    case soft
    case outline
}

/// A compact pill label for a status or category.
///
///     DSBadge("Beta")
///     DSBadge("Pro", variant: .filled)
///
/// The text scales with Dynamic Type and VoiceOver reads it as written.
public struct DSBadge: View {
    let text: String
    let color: Color?
    let variant: DSBadgeVariant

    @DSThemed private var theme

    /// - Parameter color: Fill (filled) / tint (soft, outline). Defaults to the theme accent.
    public init(
        _ text: String,
        color: Color? = nil,
        variant: DSBadgeVariant = .soft
    ) {
        self.text = text
        self.color = color
        self.variant = variant
    }

    public var body: some View {
        Text(text)
            .dsFont(.buttonSmall)
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, DSSpacing.sm)
            .padding(.vertical, DSSpacing.xxs)
            .background(backgroundColor)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(variant == .outline ? strokeColor : .clear, lineWidth: 1)
            )
    }

    private var strokeColor: Color {
        color ?? theme.ink
    }

    private var foregroundColor: Color {
        switch variant {
        case .filled: return color == nil ? theme.onAccent : theme.palette.textOnPrimary
        case .soft:   return color ?? theme.ink
        case .outline: return color ?? theme.ink
        }
    }

    private var backgroundColor: Color {
        let resolved = color ?? theme.accent
        switch variant {
        case .filled: return resolved
        case .soft:   return resolved.opacity(0.12)
        case .outline: return .clear
        }
    }
}

// MARK: - Notification Count Badge

/// An unread count in a filled capsule. Renders nothing at 0 or below and caps at "99+".
///
/// The number scales with Dynamic Type up to `xxxLarge`, so it stays in proportion with the
/// fixed-size icons and tab items it usually sits on.
public struct DSCountBadge: View {
    let count: Int
    let color: Color?

    /// - Parameter color: Fill color. Defaults to the palette's error color.
    public init(count: Int, color: Color? = nil) {
        self.count = count
        self.color = color
    }

    public var body: some View {
        if let text = DSBadgeLogic.countText(count) {
            // The cap sits outside the label so its scaled metrics see the capped size too.
            DSCountBadgeLabel(text: text, color: color)
                .dynamicTypeSize(...DSBadgeLogic.countBadgeLargestTypeSize)
        }
    }
}

private struct DSCountBadgeLabel: View {
    let text: String
    let color: Color?

    @DSThemed private var theme
    @ScaledMetric(relativeTo: .caption2) private var minSide: CGFloat = DSSpacing.lg

    var body: some View {
        Text(text)
            .dsFont(.badge)
            .foregroundStyle(theme.palette.textOnPrimary)
            .padding(.horizontal, DSSpacing.xxs)
            .frame(minWidth: minSide, minHeight: minSide)
            .background(color ?? theme.palette.error)
            .clipShape(Capsule())
    }
}

// MARK: - Avatar

/// A circular avatar: a remote photo, or tinted initials while it loads, if it fails or
/// without a URL. A name with no letters shows a person glyph instead of an empty circle.
///
/// VoiceOver reads one image named after the person ("Ada Lovelace"), never the initials.
public struct DSAvatar: View {
    let name: String
    let imageURL: URL?
    let size: CGFloat

    @DSThemed private var theme

    public init(name: String, imageURL: URL? = nil, size: CGFloat = 40) {
        self.name = name
        self.imageURL = imageURL
        self.size = DSBadgeLogic.avatarSize(size)
    }

    public var body: some View {
        Group {
            if let imageURL {
                AsyncImage(url: imageURL) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(width: size, height: size)
                            .clipShape(Circle())
                    default:
                        initialsView
                    }
                }
            } else {
                initialsView
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityName ?? "")
        .accessibilityAddTraits(.isImage)
        .accessibilityHidden(accessibilityName == nil)
    }

    private var accessibilityName: String? {
        DSBadgeLogic.accessibilityLabel(for: name)
    }

    private var initialsView: some View {
        ZStack {
            Circle()
                .fill(theme.accent.opacity(0.15))

            let initials = DSBadgeLogic.initials(for: name)
            if initials.isEmpty {
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(theme.ink)
            } else {
                Text(initials)
                    .font(.system(size: size * 0.4, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.ink)
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Preview

#if DEBUG
private struct DSBadgePreviewHost: View {
    var body: some View {
        VStack(spacing: DSSpacing.xl) {
            HStack(spacing: DSSpacing.xs) {
                DSBadge("Beta")
                DSBadge("Pro", variant: .filled)
                DSBadge("Draft", variant: .outline)
                DSBadge("Live", color: DSColors.success)
            }
            HStack(spacing: DSSpacing.md) {
                DSCountBadge(count: 3)
                DSCountBadge(count: 42)
                DSCountBadge(count: 120)
            }
            HStack(spacing: DSSpacing.md) {
                DSAvatar(name: "Ada Lovelace", size: DSSpacing.huge)
                DSAvatar(name: "grace hopper (she/her)", size: DSSpacing.huge)
                DSAvatar(name: "", size: DSSpacing.huge)
            }
        }
        .padding(DSSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dsBackdrop()
    }
}

#Preview("Badge & Avatar — Light") {
    DSBadgePreviewHost()
        .preferredColorScheme(.light)
}

#Preview("Badge & Avatar — Dark") {
    DSBadgePreviewHost()
        .preferredColorScheme(.dark)
}
#endif
