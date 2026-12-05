import SwiftUI
import VelvetUI

/// How much ink the Gallery asks for before a signature counts: a stray tap is 0.
enum SignatureGate {
    static let minInk: CGFloat = 40

    static func strokes(_ signature: DSSignature) -> String {
        let count: Int = signature.strokes.count
        return count == 1 ? "1 stroke" : "\(count) strokes"
    }
}

struct SignaturePadScreen: View {
    @State private var delivery = DSSignature()
    @State private var exported: CGImage?
    @State private var initials = DSSignature()
    @State private var closed = DSSignature()

    var body: some View {
        GalleryScreen(title: "Signature Pad", caption: "Sign with a finger, export a clean image") {
            LabeledExample("Accept a delivery") {
                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.md) {
                        Text("Sign to accept delivery").ds(.title3)
                        DSSignaturePad(signature: $delivery)
                        HStack {
                            Text("\(Int(delivery.inkLength)) pt of ink")
                                .ds(.footnote, color: DSColors.textSecondary)
                            Spacer()
                            DSButton("Accept", size: .small) {
                                exported = delivery.cgImage(color: .black)
                            }
                            .disabled(delivery.inkLength < SignatureGate.minInk)
                        }
                    }
                }
                if let exported {
                    DSCard(style: .flat) {
                        VStack(alignment: .leading, spacing: DSSpacing.xs) {
                            Text("cgImage(color: .black): \(exported.width) × \(exported.height) px")
                                .ds(.footnote, color: DSColors.textSecondary)
                            Image(decorative: exported, scale: 3)
                                .padding(DSSpacing.xs)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: DSRadius.control))
                        }
                    }
                }
            }

            LabeledExample("Initials — your own ink, prompt and Undo") {
                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.sm) {
                        DSSignaturePad(signature: $initials, placeholder: "Initial here",
                                       color: DSColors.secondary, accessibilityLabel: "Initials")
                        DSButton("Undo", variant: .ghost, size: .small) { initials.undo() }
                            .disabled(initials.isEmpty)
                    }
                }
            }

            LabeledExample("Disabled") {
                DSCard {
                    DSSignaturePad(signature: $closed, placeholder: "Signing is closed",
                                   accessibilityLabel: "Closed signature")
                        .disabled(true)
                }
            }

            Text("Slow down and the ink thickens; flick and it thins. A tap leaves a dot, which doesn't unlock Accept: the screen gates it on 40 pt of ink. The Clear button springs in once there is ink. On a device the first touch on an empty pad gives a soft tick.")
                .ds(.caption1, color: DSColors.textTertiary)
        }
        .onChange(of: delivery) { _, new in
            if new.isEmpty { exported = nil }
        }
    }
}

/// Recording stage: a delivery card with the pad, a stroke count the UI test
/// reads ("signature.strokes"), and an Accept button that unlocks after 40 pt
/// of ink. No autoplay: signing is the demo.
struct SignaturePadStage: View {
    @State private var signature = DSSignature()
    @State private var accepted = false

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                Text("Sign to accept delivery").ds(.title3)
                DSSignaturePad(signature: $signature)
                    .frame(height: DSSpacing.massive * 3)
                HStack {
                    Text(SignatureGate.strokes(signature))
                        .ds(.footnote, color: DSColors.textSecondary)
                        .accessibilityIdentifier("signature.strokes")
                    Spacer()
                    DSButton(accepted ? "Accepted" : "Accept", size: .small) { accepted = true }
                        .disabled(signature.inkLength < SignatureGate.minInk)
                }
            }
        }
        .onChange(of: signature) { _, _ in accepted = false }
    }
}
