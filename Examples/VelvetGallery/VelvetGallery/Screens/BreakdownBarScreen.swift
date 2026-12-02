import SwiftUI
import VelvetUI

/// Sample breakdowns for the screen and the stage.
private enum BreakdownData {
    /// A 128 GB phone, in GB.
    static let storage: [DSBreakdownSegment] = [
        DSBreakdownSegment("Photos", value: 61.4),
        DSBreakdownSegment("Apps", value: 38.2),
        DSBreakdownSegment("Messages", value: 12.9),
        DSBreakdownSegment("System", value: 9.6),
        DSBreakdownSegment("Other", value: 0.4),
    ]

    /// October's spending against a $2,000 budget.
    static let budget: [DSBreakdownSegment] = [
        DSBreakdownSegment("Rent", value: 1150),
        DSBreakdownSegment("Food", value: 340),
        DSBreakdownSegment("Transport", value: 120),
        DSBreakdownSegment("Fun", value: 95),
    ]

    /// A meal's macros, in grams, in colors of their own.
    static let macros: [DSBreakdownSegment] = [
        DSBreakdownSegment("Carbs", value: 52, color: DSColors.warning),
        DSBreakdownSegment("Protein", value: 31, color: DSColors.success),
        DSBreakdownSegment("Fat", value: 17, color: DSColors.info),
    ]

    /// Round numbers out of 100 GB, so the UI test knows where each part sits:
    /// Photos 0–45%, Apps 45–70%, System 70–80%, free 80–100%.
    static let stage: [DSBreakdownSegment] = [
        DSBreakdownSegment("Photos", value: 45),
        DSBreakdownSegment("Apps", value: 25),
        DSBreakdownSegment("System", value: 10),
    ]

    static func amount(of label: String?, in segments: [DSBreakdownSegment]) -> Double? {
        guard let label else { return nil }
        return segments.first { $0.label == label }?.value
    }
}

struct BreakdownBarScreen: View {
    @State private var part: String?
    @State private var category: String?

    var body: some View {
        GalleryScreen(title: "Breakdown Bar", caption: "One bar split into parts by share. Tap a part to lift it") {
            LabeledExample("Storage, out of 128 GB") {
                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.sm) {
                        HStack {
                            Text("iPhone").ds(.title3)
                            Spacer()
                            Text(readout(part, in: BreakdownData.storage, unit: "GB"))
                                .ds(.footnote, color: DSColors.textSecondary)
                        }
                        DSBreakdownBar(BreakdownData.storage, total: 128, selection: $part, accessibilityLabel: "Storage")
                    }
                }
            }

            LabeledExample("A budget, with what's left") {
                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.sm) {
                        Text(readout(category, in: BreakdownData.budget, unit: "USD"))
                            .ds(.footnote, color: DSColors.textSecondary)
                        DSBreakdownBar(BreakdownData.budget, total: 2000, selection: $category, restLabel: "left", accessibilityLabel: "October budget")
                    }
                }
            }

            LabeledExample("Macros, static, custom colors") {
                DSBreakdownBar(BreakdownData.macros, accessibilityLabel: "Macros")
            }

            LabeledExample("No legend") {
                DSBreakdownBar(BreakdownData.storage, total: 128, showsLegend: false, accessibilityLabel: "Storage, compact")
            }

            LabeledExample("Disabled") {
                DSBreakdownBar(BreakdownData.budget, total: 2000, selection: .constant(nil), restLabel: "left")
                    .disabled(true)
            }

            Text("With VoiceOver on, the bar is one control: it reads every part and its share, then swipe up or down to walk the parts.")
                .ds(.caption1, color: DSColors.textTertiary)
        }
    }

    private func readout(_ label: String?, in segments: [DSBreakdownSegment], unit: String) -> String {
        guard let label, let amount = BreakdownData.amount(of: label, in: segments) else { return "Tap a part" }
        return "\(label) · \(amount.formatted()) \(unit)"
    }
}

/// Recording stage: 100 GB of storage (Photos 45, Apps 25, System 10, 20 free).
/// The bar is the accessibility element "Storage"; its value is the summary
/// ("Photos 45%, Apps 25%, System 10%, 20% free") or the selected part
/// ("Apps, 25%"). The read-out under it is "Selected part", whose value is the
/// selected label or "none", which the UI test reads back.
struct BreakdownBarStage: View {
    let autoplay: Bool
    @State private var part: String?

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                // Not "Storage": the UI test finds the bar by that label.
                Text("Your phone").ds(.title3)
                DSBreakdownBar(BreakdownData.stage, total: 100, selection: $part, accessibilityLabel: "Storage")
                Text(part.map { "\($0) selected" } ?? "Tap a part")
                    .ds(.footnote, color: DSColors.textSecondary)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Selected part")
                    .accessibilityValue(part ?? "none")
            }
        }
        .task(id: autoplay) {
            guard autoplay else { return }
            await stageLoop {
                for label in ["Photos", "Apps", "System"] {
                    await stagePause(1.0)
                    if Task.isCancelled { return }
                    withAnimation(DSAnimation.springSnappy) { part = label }
                }
                await stagePause(1.0)
                withAnimation(DSAnimation.springSnappy) { part = nil }
            }
        }
    }
}
