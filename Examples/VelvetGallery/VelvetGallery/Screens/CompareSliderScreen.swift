import SwiftUI
import VelvetUI

/// A stand-in photo for the compare slider: a sky, a sun and two hills, drawn
/// from theme-independent palette colours so every launch looks the same.
struct CompareScene: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [DSColors.info, DSColors.primary], startPoint: .top, endPoint: .bottom)
            Image(systemName: "sun.max.fill")
                .dsFont(.title1)
                .foregroundStyle(DSColors.warning)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(DSSpacing.xl)
            Image(systemName: "mountain.2.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(DSColors.success)
                .padding(.horizontal, DSSpacing.md)
        }
        .accessibilityHidden(true)
    }
}

/// A stand-in room: bare walls before, furnished after.
struct CompareRoom: View {
    let furnished: Bool

    var body: some View {
        ZStack {
            (furnished ? DSColors.secondary.opacity(0.35) : DSColors.textTertiary.opacity(0.35))
            HStack(alignment: .bottom, spacing: DSSpacing.xl) {
                Image(systemName: furnished ? "sofa.fill" : "shippingbox")
                Image(systemName: furnished ? "lamp.floor.fill" : "paintbrush")
            }
            .dsFont(.largeTitle)
            .foregroundStyle(furnished ? DSColors.secondary : DSColors.textSecondary)
        }
        .accessibilityHidden(true)
    }
}

struct CompareSliderScreen: View {
    @State private var filter = 0.5
    @State private var room = 0.3
    @State private var locked = 0.5
    @State private var isEnabled = false

    var body: some View {
        GalleryScreen(title: "Compare Slider", caption: "Before and after, split by a handle you drag") {
            LabeledExample("A photo filter — tap or drag") {
                DSCompareSlider(position: $filter, beforeLabel: "Original", afterLabel: "Vivid",
                                accessibilityLabel: "Filter comparison") {
                    CompareScene().grayscale(1)
                } after: {
                    CompareScene()
                }
                .frame(height: DSSpacing.massive * 4)
                Text("Original \(Int((filter * 100).rounded()))% · Vivid \(100 - Int((filter * 100).rounded()))%")
                    .ds(.footnote, color: DSColors.textSecondary)
            }

            LabeledExample("In a card — a renovation") {
                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.sm) {
                        Text("Living room").ds(.title3)
                        DSCompareSlider(position: $room, accessibilityLabel: "Living room, before and after") {
                            CompareRoom(furnished: false)
                        } after: {
                            CompareRoom(furnished: true)
                        }
                        .aspectRatio(4 / 3, contentMode: .fit)
                    }
                }
            }

            LabeledExample("States") {
                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.lg) {
                        DSCompareSlider(position: $locked, beforeLabel: nil, afterLabel: nil,
                                        accessibilityLabel: "Compare, states demo") {
                            CompareScene().grayscale(1)
                        } after: {
                            CompareScene()
                        }
                        .frame(height: DSSpacing.massive * 2)
                        .disabled(!isEnabled)
                        DSToggle("Enable the slider above (no labels)", isOn: $isEnabled,
                                 onColor: DSColors.textSecondary)
                    }
                }
            }

            Text("Tap anywhere to move the handle there, or drag it sideways; a vertical drag still scrolls the page. The labels fade as their side gets narrow. On a device the handle ticks when you catch it and when you cross the middle, and the ends give a firm detent. With VoiceOver on, swipe up or down to move a tenth.")
                .ds(.caption1, color: DSColors.textTertiary)
        }
    }
}

/// Recording stage: a filter comparison at an even split, one adjustable
/// element "Photo comparison" whose value ("Before 50 percent, After 50
/// percent") the UI test reads back. Autoplay sweeps the handle across.
struct CompareSliderStage: View {
    let autoplay: Bool
    @State private var position = 0.5

    var body: some View {
        DSCompareSlider(position: $position, accessibilityLabel: "Photo comparison") {
            CompareScene().grayscale(1)
        } after: {
            CompareScene()
        }
        .frame(height: DSSpacing.massive * 5)
        .environment(\.locale, Locale(identifier: "en_US"))
        .task(id: autoplay) {
            guard autoplay else { return }
            await stageLoop {
                withAnimation(DSAnimation.springSmooth) { position = 0.5 }
                await stagePause(1.0)
                if Task.isCancelled { return }
                withAnimation(DSAnimation.springSmooth) { position = 0.15 }
                await stagePause(1.2)
                if Task.isCancelled { return }
                withAnimation(DSAnimation.springSmooth) { position = 0.85 }
                await stagePause(1.2)
                if Task.isCancelled { return }
                withAnimation(DSAnimation.springSmooth) { position = 0.5 }
                await stagePause(0.8)
            }
        }
    }
}
