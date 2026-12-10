import SwiftUI
import VelvetUI

/// One isolated, chrome-free view per component, for screen recording.
/// Raw values are the stage IDs and double as the clip file names
/// (`clips/<ID>.mp4`).
enum Stage: String, CaseIterable, Identifiable {
    case Showcase, Hero, DSButton, DSIconButton, DSCard, DSTextField, DSCodeField, DSBadge
    case DSFlipCard
    case DSAvatar, DSListCell, DSToast, DSEmptyState, DSSegmentedControl, DSToggle
    case DSRating, DSPageControl, DSStepper, DSSlideToConfirm, DSThinkingIndicator
    case DSTypewriterText, Progress, Motion
    case DSActivityRings
    case DSHoldToConfirm
    case DSTabBar, DSCarousel, DSSheet, DSNumberTicker, Charts, DSSkeleton
    case DSAvatarGroup
    case DSTimeline
    case DSSuccessCheck, DSConfetti, DSSurge
    case DSRadioGroup
    case DSCheckbox
    case DSAudioBars
    case DSScrollReveal
    case DSMarquee
    case DSFlowLayout
    case DSChip
    case DSSlider
    case DSTiltCard
    case DSDisclosureGroup
    case DSExpandableText
    case DSLikeButton
    case DSKeypad
    case DSRangeSlider
    case DSCircularSlider
    case DSReactionBar
    case DSSectionIndex
    case DSTagField
    case DSDayStrip
    case DSCountdown
    case DSStoryProgress
    case DSPasswordStrength
    case DSSwipeDeck
    case DSHeatmap
    case DSRulerPicker
    case DSWaveform
    case DSBreakdownBar
    case DSSignaturePad
    case DSCompareSlider
    case OnboardingFlow, SettingsFlow, CheckoutFlow

    var id: String { rawValue }

    /// True for the example flows, which fill the screen and draw their own backdrop.
    var isFullScreen: Bool {
        switch self {
        case .OnboardingFlow, .SettingsFlow, .CheckoutFlow: return true
        default: return false
        }
    }

    /// True when the stage can drive itself in a calm loop.
    var supportsAutoplay: Bool {
        switch self {
        case .Showcase, .Hero, .DSButton, .DSIconButton, .DSCard, .DSSlideToConfirm,
             .DSTextField, .DSBadge, .DSAvatar, .DSListCell, .DSEmptyState,
             .OnboardingFlow, .SettingsFlow, .CheckoutFlow:
            return false
        case .DSHoldToConfirm:
            return false   // the gesture is the demo
        case .DSSectionIndex:
            return false   // slide along the letters by hand
        case .DSTiltCard:
            return false   // drag it by hand
        case .DSExpandableText:
            // The expansion state is private to the component: tap Show more by hand.
            return false
        case .DSLikeButton:
            return false   // the beat belongs to the tap: record it by hand
        case .DSSignaturePad:
            return false   // signing is the demo
        default:
            return true
        }
    }
}

enum StageBackground: String, CaseIterable, Identifiable {
    case neutral, sunset, aurora, lagoon

    var id: String { rawValue }
    var label: String { rawValue.capitalized }

    var style: DSThemeStyle {
        switch self {
        case .neutral: return .neutral
        case .sunset:  return .sunset
        case .aurora:  return .aurora
        case .lagoon:  return .lagoon
        }
    }
}

/// UserDefaults keys. Launch arguments (`-VelvetStage Hero`) land in
/// `UserDefaults.standard`, and are copied into the persisted settings once at
/// launch so the in-app pickers keep working afterwards.
enum StageDefaults {
    static let stageKey = "VelvetStage"
    static let backgroundKey = "VelvetStageBackground"
    static let autoplayKey = "VelvetStageAutoplay"
    static let appearanceKey = "VelvetAppearance"

    static let storedBackground = "gallery.stage.background"
    static let storedAutoplay = "gallery.stage.autoplay"
    static let storedAppearance = "gallery.appearance"

    /// The stage requested at launch, if any (invalid IDs are ignored).
    static func launchStage() -> Stage? {
        UserDefaults.standard.string(forKey: stageKey).flatMap(Stage.init(rawValue:))
    }

    /// Applies launch-argument overrides for background, autoplay and appearance.
    /// Invalid values are ignored, leaving the stored (or default) setting.
    static func applyLaunchArguments() {
        let d = UserDefaults.standard
        if let raw = d.string(forKey: backgroundKey)?.lowercased(),
           StageBackground(rawValue: raw) != nil {
            d.set(raw, forKey: storedBackground)
        }
        if let raw = d.string(forKey: autoplayKey)?.lowercased() {
            if ["yes", "true", "1"].contains(raw) { d.set(true, forKey: storedAutoplay) }
            if ["no", "false", "0"].contains(raw) { d.set(false, forKey: storedAutoplay) }
        }
        if let raw = d.string(forKey: appearanceKey)?.lowercased(),
           Appearance(rawValue: raw) != nil {
            d.set(raw, forKey: storedAppearance)
        }
    }
}
