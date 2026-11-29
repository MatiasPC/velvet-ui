import SwiftUI
import VelvetUI

struct RulerPickerScreen: View {
    @State private var weight: Double = 68.4
    @State private var height: Double = 172
    @State private var tip: Double = 18
    @State private var isEnabled = false

    var body: some View {
        GalleryScreen(title: "Ruler Picker", caption: "A tape of ticks that slides under a fixed needle") {
            LabeledExample("Body weight — 30…200 kg in tenths") {
                DSCard {
                    VStack(spacing: DSSpacing.md) {
                        Text(weight.formatted(.number.precision(.fractionLength(1))) + " kg")
                            .ds(.displayMedium)
                        DSRulerPicker(value: $weight, in: 30...200, step: 0.1,
                                      accessibilityLabel: "Weight, kilograms")
                    }
                }
            }

            LabeledExample("Height — whole centimetres, a label every 10") {
                DSCard {
                    VStack(spacing: DSSpacing.md) {
                        Text("\(Int(height)) cm").ds(.title2)
                        DSRulerPicker(value: $height, in: 120...220, accessibilityLabel: "Height")
                    }
                }
            }

            LabeledExample("Tip — a custom needle colour") {
                DSCard {
                    VStack(spacing: DSSpacing.md) {
                        Text("Tip \(Int(tip))%").ds(.title3)
                        DSRulerPicker(value: $tip, in: 0...30, accent: DSColors.secondary,
                                      accessibilityLabel: "Tip, percent")
                        HStack(spacing: DSSpacing.xs) {
                            ForEach([10.0, 15, 20, 25], id: \.self) { preset in
                                DSButton("\(Int(preset))%", variant: .secondary, size: .small) { tip = preset }
                            }
                        }
                    }
                }
            }

            LabeledExample("States") {
                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.lg) {
                        DSRulerPicker(value: $tip, in: 0...30, accessibilityLabel: "Tip, states demo")
                            .disabled(!isEnabled)
                        DSToggle("Enable the ruler above", isOn: $isEnabled, onColor: DSColors.textSecondary)
                    }
                }
            }

            Text("Drag the tape, or flick it: it glides on and springs onto the nearest notch. The presets spring the tape to a new value. On a device every notch ticks as it passes the needle and the ends give a firm detent. With VoiceOver on, swipe up or down on the ruler to move one notch.")
                .ds(.caption1, color: DSColors.textTertiary)
        }
    }
}

/// Recording stage: a height ruler, 120–220 cm in whole centimetres, starting
/// at 170. The ruler is one adjustable element, "Height", whose value the UI
/// test reads back; the read-out above it is the same number in large type.
struct RulerPickerStage: View {
    let autoplay: Bool
    @State private var height: Double = 170

    var body: some View {
        DSCard {
            VStack(spacing: DSSpacing.md) {
                Text("\(Int(height)) cm").ds(.displayMedium)
                DSRulerPicker(value: $height, in: 120...220, accessibilityLabel: "Height")
            }
        }
        .environment(\.locale, Locale(identifier: "en_US"))
        .task(id: autoplay) {
            guard autoplay else { return }
            await stageLoop {
                for target in [182.0, 164, 220, 120, 170] {
                    await stagePause(1.0)
                    if Task.isCancelled { return }
                    height = target
                }
                await stagePause(1.0)
            }
        }
    }
}
