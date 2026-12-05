import XCTest
import SwiftUI
@testable import VelvetUI

// Every code snippet on docs/components/DSSignaturePad.md lives here verbatim,
// so a drifting API breaks the build instead of the docs.
enum DocSnippetsSignaturePad {
    struct DeliverySignature: View {
        @State private var signature = DSSignature()

        var body: some View {
            DSCard {
                VStack(alignment: .leading, spacing: DSSpacing.md) {
                    Text("Sign to accept delivery").ds(.title3)
                    DSSignaturePad(signature: $signature)
                    DSButton("Accept", isFullWidth: true) {
                        if let image = signature.cgImage(color: .black) {
                            upload(image)
                        }
                    }
                    .disabled(signature.inkLength < 40)   // a stray tap isn't a signature
                }
            }
        }

        private func upload(_ image: CGImage) { /* encode as PNG and send */ }
    }

    struct SignaturePadVariantsDemo: View {
        @State private var signature = DSSignature()

        var body: some View {
            VStack(spacing: DSSpacing.lg) {
                // Your own prompt, ink and VoiceOver name, and a taller pad.
                DSSignaturePad(signature: $signature, placeholder: "Initial here",
                               color: DSColors.secondary, accessibilityLabel: "Initials")
                    .frame(height: 220)
                // Your own Undo, next to the built-in Clear.
                DSButton("Undo", variant: .ghost, size: .small) { signature.undo() }
                    .disabled(signature.isEmpty)
                // Dimmed and inert, e.g. after submitting.
                DSSignaturePad(signature: $signature).disabled(true)
            }
        }
    }
}

/// The rules behind `DSSignaturePad`: the pen's width, smoothing, clamping,
/// bounds, export, the spoken value and the haptic beat. All of it lives in
/// `DSSignatureLogic`, `DSSignaturePen` and `DSSignature`, which hold no view state.
@MainActor
final class DSSignaturePadTests: XCTestCase {

    /// A stroke drawn by a pen moving right at `speed` points per second,
    /// one sample every 1/120 s.
    private func stroke(speed: Double, samples: Int = 60, from origin: CGPoint = CGPoint(x: 10, y: 50)) -> DSSignatureStroke {
        var pen = DSSignaturePen()
        var stroke = pen.down(at: origin, time: 0)
        let dt = 1.0 / 120
        for i in 1...samples {
            let point = CGPoint(x: origin.x + CGFloat(speed * dt * Double(i)), y: origin.y)
            pen.move(to: point, time: dt * Double(i), in: &stroke)
        }
        return stroke
    }

    // MARK: - Width

    func testSlowIsThickAndFastIsThin() {
        XCTAssertEqual(DSSignatureLogic.targetWidth(speed: 0), DSSignatureLogic.maxWidth)
        XCTAssertEqual(DSSignatureLogic.targetWidth(speed: DSSignatureLogic.fastSpeed), DSSignatureLogic.minWidth)
        XCTAssertEqual(DSSignatureLogic.targetWidth(speed: 10_000), DSSignatureLogic.minWidth)
        XCTAssertEqual(DSSignatureLogic.targetWidth(speed: .infinity), DSSignatureLogic.minWidth)
        XCTAssertEqual(DSSignatureLogic.targetWidth(speed: -5), DSSignatureLogic.maxWidth)
        let half = DSSignatureLogic.targetWidth(speed: DSSignatureLogic.fastSpeed / 2)
        XCTAssertEqual(half, (DSSignatureLogic.minWidth + DSSignatureLogic.maxWidth) / 2, accuracy: 1e-9)
    }

    func testTheWidthEasesTowardItsTarget() {
        let start = DSSignatureLogic.startWidth
        let next = DSSignatureLogic.nextWidth(previous: start, speed: 0)
        XCTAssertGreaterThan(next, start)
        XCTAssertLessThan(next, DSSignatureLogic.maxWidth, "One sample moves part of the way, not all of it.")
        XCTAssertEqual(DSSignatureLogic.nextWidth(previous: .nan, speed: .nan), DSSignatureLogic.nextWidth(previous: start, speed: .infinity))
        XCTAssertLessThanOrEqual(DSSignatureLogic.nextWidth(previous: 99, speed: 0), DSSignatureLogic.maxWidth)
    }

    func testASlowStrokeEndsThickerThanAFastOne() {
        let slow = stroke(speed: 60)
        let fast = stroke(speed: 2_400)
        XCTAssertGreaterThan(slow.width(at: slow.points.count - 1), DSSignatureLogic.maxWidth - 0.25)
        XCTAssertLessThan(fast.width(at: fast.points.count - 1), DSSignatureLogic.minWidth + 0.1)
    }

    // MARK: - Pen

    func testThePenDropsSamplesThatBarelyMove() {
        var pen = DSSignaturePen()
        var stroke = pen.down(at: CGPoint(x: 10, y: 10), time: 0)
        XCTAssertFalse(pen.move(to: CGPoint(x: 10.5, y: 10), time: 0.01, in: &stroke))
        XCTAssertTrue(pen.move(to: CGPoint(x: 12, y: 10), time: 0.02, in: &stroke))
        XCTAssertFalse(pen.move(to: CGPoint(x: CGFloat.nan, y: 10), time: 0.03, in: &stroke))
        XCTAssertEqual(stroke.points, [CGPoint(x: 10, y: 10), CGPoint(x: 12, y: 10)])
        XCTAssertEqual(stroke.widths.count, stroke.points.count)
    }

    func testSamplesInTheSameInstantAreNotInfinitelyFast() {
        var pen = DSSignaturePen()
        var stroke = pen.down(at: .zero, time: 5)
        pen.move(to: CGPoint(x: 2, y: 0), time: 5, in: &stroke)
        // 2 pt over the 1/240 s floor is 480 pt/s: still heading thicker than the minimum.
        XCTAssertGreaterThan(stroke.width(at: 1), DSSignatureLogic.minWidth)
    }

    func testALiftedPenStartsAFreshStroke() {
        var pen = DSSignaturePen()
        var first = pen.down(at: .zero, time: 0)
        pen.move(to: CGPoint(x: 50, y: 0), time: 0.01, in: &first)
        pen.lift()
        var orphan = first
        XCTAssertFalse(pen.move(to: CGPoint(x: 80, y: 0), time: 0.02, in: &orphan), "No stroke without a touch-down.")
        let second = pen.down(at: CGPoint(x: 5, y: 5), time: 1)
        XCTAssertEqual(second.points, [CGPoint(x: 5, y: 5)])
        XCTAssertEqual(second.width(at: 0), DSSignatureLogic.startWidth)
    }

    func testPointsStayOnThePad() {
        let size = CGSize(width: 300, height: 160)
        XCTAssertEqual(DSSignatureLogic.clamped(CGPoint(x: -20, y: 400), to: size), CGPoint(x: 0, y: 160))
        XCTAssertEqual(DSSignatureLogic.clamped(CGPoint(x: 120, y: 80), to: size), CGPoint(x: 120, y: 80))
        XCTAssertEqual(DSSignatureLogic.clamped(CGPoint(x: CGFloat.nan, y: .infinity), to: size), CGPoint(x: 0, y: 0))
    }

    // MARK: - Smoothing

    func testADotIsOneRoundPiece() {
        let dot = DSSignatureStroke(points: [CGPoint(x: 4, y: 4)], widths: [3])
        XCTAssertEqual(DSSignatureLogic.segments(of: dot), [
            .init(start: CGPoint(x: 4, y: 4), control: nil, end: CGPoint(x: 4, y: 4), width: 3)
        ])
    }

    func testCurvesRunFromMidpointToMidpoint() {
        let points = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0), CGPoint(x: 10, y: 10), CGPoint(x: 20, y: 10)]
        let stroke = DSSignatureStroke(points: points, widths: [2, 3, 4, 5])
        let pieces = DSSignatureLogic.segments(of: stroke)
        XCTAssertEqual(pieces.count, points.count)
        XCTAssertEqual(pieces.first, .init(start: points[0], control: nil, end: CGPoint(x: 5, y: 0), width: 2))
        XCTAssertEqual(pieces[1], .init(start: CGPoint(x: 5, y: 0), control: points[1], end: CGPoint(x: 10, y: 5), width: 3))
        XCTAssertEqual(pieces[2], .init(start: CGPoint(x: 10, y: 5), control: points[2], end: CGPoint(x: 15, y: 10), width: 4))
        XCTAssertEqual(pieces.last, .init(start: CGPoint(x: 15, y: 10), control: nil, end: points[3], width: 5))
        // The pieces join end to start: one unbroken line.
        for (a, b) in zip(pieces, pieces.dropFirst()) { XCTAssertEqual(a.end, b.start) }
    }

    func testMissingOrWildWidthsFallBackSafely() {
        // Decoded data can disagree with itself; the reader never crashes or draws a hairline.
        let stroke = DSSignatureStroke(points: [.zero, CGPoint(x: 9, y: 0), CGPoint(x: 18, y: 0)], widths: [.nan, 99])
        XCTAssertEqual(stroke.width(at: 0), DSSignatureLogic.startWidth)
        XCTAssertEqual(stroke.width(at: 1), DSSignatureLogic.maxWidth)
        XCTAssertEqual(stroke.width(at: 2), DSSignatureLogic.startWidth)
        XCTAssertEqual(DSSignatureLogic.widthBucket(1.5), 6)
        XCTAssertEqual(DSSignatureLogic.widthBucket(1.6), 6)
    }

    // MARK: - Signature

    func testEmptyUndoAndClear() {
        var signature = DSSignature()
        XCTAssertTrue(signature.isEmpty)
        XCTAssertEqual(signature.inkLength, 0)
        XCTAssertEqual(signature.bounds, .zero)
        signature.undo()   // nothing to undo: no crash
        signature.strokes = [stroke(speed: 600), stroke(speed: 600, from: CGPoint(x: 10, y: 100))]
        signature.undo()
        XCTAssertEqual(signature.strokes.count, 1)
        signature.clear()
        XCTAssertTrue(signature.isEmpty)
    }

    func testInkLengthIgnoresATapAndMeasuresTheTravel() {
        var signature = DSSignature()
        signature.strokes = [DSSignatureStroke(points: [CGPoint(x: 3, y: 3)], widths: [3])]
        XCTAssertEqual(signature.inkLength, 0, "A stray tap is no ink.")
        signature.strokes.append(DSSignatureStroke(points: [.zero, CGPoint(x: 30, y: 40), CGPoint(x: 30, y: 50)], widths: [2, 2, 2]))
        XCTAssertEqual(signature.inkLength, 60, accuracy: 1e-9)
    }

    func testBoundsIncludeHalfTheLine() {
        var signature = DSSignature()
        signature.strokes = [DSSignatureStroke(points: [CGPoint(x: 10, y: 20), CGPoint(x: 50, y: 30)], widths: [4, 4])]
        XCTAssertEqual(signature.bounds, CGRect(x: 8, y: 18, width: 44, height: 14))
        let box = DSSignatureLogic.exportBox(for: signature.bounds)
        XCTAssertEqual(box, CGRect(x: 0, y: 10, width: 60, height: 30))
        XCTAssertEqual(DSSignatureLogic.exportBox(for: .zero), .zero)
    }

    func testItRoundTripsThroughCodable() throws {
        var signature = DSSignature()
        signature.strokes = [stroke(speed: 300), DSSignatureStroke(points: [CGPoint(x: 7, y: 7)], widths: [3])]
        let data = try JSONEncoder().encode(signature)
        XCTAssertEqual(try JSONDecoder().decode(DSSignature.self, from: data), signature)
    }

    // MARK: - Export

    func testTheExportIsCroppedToTheInk() throws {
        var signature = DSSignature()
        XCTAssertNil(signature.cgImage(color: .black))
        signature.strokes = [DSSignatureStroke(points: [CGPoint(x: 10, y: 20), CGPoint(x: 50, y: 30)], widths: [4, 4])]
        let image = try XCTUnwrap(signature.cgImage(color: .black, scale: 2))
        // The box is 60 × 30 pt (see above): 120 × 60 px at 2×.
        XCTAssertEqual(Double(image.width), 120, accuracy: 1)
        XCTAssertEqual(Double(image.height), 60, accuracy: 1)
    }

    // MARK: - VoiceOver and haptics

    func testItReadsEmptyOrSigned() {
        var signature = DSSignature()
        XCTAssertEqual(DSSignatureLogic.accessibilityValue(signature), "Empty")
        signature.strokes = [stroke(speed: 300)]
        XCTAssertEqual(DSSignatureLogic.accessibilityValue(signature), "Signed")
    }

    func testOnlyTheFirstInkTicks() {
        XCTAssertEqual(DSSignatureLogic.penDownHaptic(padIsEmpty: true), .soft)
        XCTAssertNil(DSSignatureLogic.penDownHaptic(padIsEmpty: false))
    }

    // MARK: - Rendering

    func testItRendersOnABackdrop() {
        var signature = DSSignature()
        signature.strokes = [stroke(speed: 300), stroke(speed: 900, from: CGPoint(x: 20, y: 90))]
        let view = DSSignaturePad(signature: .constant(signature))
            .frame(width: 320, height: 180)
            .padding(DSSpacing.md)
            .dsBackdrop()
            .dsTheme(DSTheme())
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        #if canImport(UIKit)
        XCTAssertNotNil(renderer.uiImage)
        #elseif canImport(AppKit)
        XCTAssertNotNil(renderer.nsImage)
        #endif
    }
}
