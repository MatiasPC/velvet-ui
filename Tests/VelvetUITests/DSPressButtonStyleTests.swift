import XCTest
@testable import VelvetUI

/// Pins the shared press (`DSPressButtonStyle`) and keeps the library off the
/// `@State isPressed` + `DragGesture(minimumDistance: 0)` pattern, which can
/// miss its `onEnded` when a touch turns into a scroll and leave a control
/// shrunk (see engineering notes, "Press feedback inside a scroll view").
final class DSPressButtonStyleTests: XCTestCase {

    // MARK: - The style

    func testDefaultScaleIsTheSharedPress() {
        XCTAssertEqual(DSPressButtonStyle().scale, DSPress.scale)
        XCTAssertEqual(DSPressButtonStyle(scale: DSPress.iconScale).scale, DSPress.iconScale)
    }

    func testPressScalesDownNeverUp() {
        for scale in [DSPress.scale, DSPress.iconScale] {
            XCTAssertLessThan(scale, 1)
            XCTAssertGreaterThan(scale, 0.8)
        }
        XCTAssertLessThan(DSPress.iconScale, DSPress.scale, "Small icon targets need the bigger dip")
    }

    func testDisabledDimsButStaysLegible() {
        XCTAssertEqual(DSPressButtonStyle.opacity(isEnabled: true), 1)
        let disabled = DSPressButtonStyle.opacity(isEnabled: false)
        XCTAssertLessThan(disabled, 1)
        XCTAssertGreaterThanOrEqual(disabled, 0.4)
    }

    // MARK: - No drag-tracked presses left in the library

    // `Tests/VelvetUITests/DSPressButtonStyleTests.swift` -> repo root
    private var root: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    func testNoComponentTracksPressWithADragGesture() throws {
        let sources = root.appendingPathComponent("Sources/VelvetUI")
        let enumerator = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        let pattern = try NSRegularExpression(pattern: #"onChanged\s*\{[^}]*isPressed\s*=\s*true"#)

        var checked = 0
        var offenders: [String] = []
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            let text = try String(contentsOf: url, encoding: .utf8)
            checked += 1
            if pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil {
                offenders.append(url.lastPathComponent)
            }
        }

        XCTAssertGreaterThan(checked, 10, "Didn't find the library sources at \(sources.path)")
        XCTAssertTrue(
            offenders.isEmpty,
            "Track the press with a ButtonStyle (DSPressButtonStyle), not a DragGesture: \(offenders.sorted().joined(separator: ", "))"
        )
    }
}
