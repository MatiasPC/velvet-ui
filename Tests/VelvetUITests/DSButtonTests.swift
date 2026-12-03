import XCTest
import SwiftUI
@testable import VelvetUI

/// Pins `DSButton`'s state rules (`DSButtonAppearance`): what it shows, what
/// VoiceOver reads and whether a tap runs the action, for loading and disabled.
/// Doc snippets for the button live in `DocSnippetsInputsTests`.
final class DSButtonTests: XCTestCase {
    typealias Appearance = DSButtonAppearance

    // MARK: - Resting

    func testRestingButtonShowsItsTitleAndTakesTaps() {
        let resting = Appearance(isLoading: false, isEnabled: true)
        XCTAssertTrue(resting.showsContent)
        XCTAssertFalse(resting.showsSpinner)
        XCTAssertTrue(resting.acceptsTaps)
        XCTAssertEqual(resting.opacity, 1)
        XCTAssertEqual(resting.accessibilityValue, "", "A resting button has no value to read.")
    }

    // MARK: - Loading

    func testLoadingSwapsTheTitleForASpinner() {
        let loading = Appearance(isLoading: true, isEnabled: true)
        XCTAssertTrue(loading.showsSpinner)
        XCTAssertFalse(loading.showsContent, "The title is drawn clear under the spinner.")
    }

    func testLoadingIgnoresTaps() {
        XCTAssertFalse(Appearance(isLoading: true, isEnabled: true).acceptsTaps)
    }

    func testLoadingIsAnnouncedAfterTheTitle() {
        XCTAssertEqual(Appearance(isLoading: true, isEnabled: true).accessibilityValue, "Loading")
        XCTAssertEqual(Appearance.loadingValue, "Loading")
    }

    func testLoadingFadesSlightly() {
        let opacity = Appearance(isLoading: true, isEnabled: true).opacity
        XCTAssertEqual(opacity, Appearance.loadingOpacity)
        XCTAssertLessThan(opacity, 1)
        XCTAssertGreaterThan(opacity, Appearance.disabledOpacity, "Loading is busy, not unavailable.")
    }

    // MARK: - Disabled

    func testDisabledDimsAndIgnoresTaps() {
        let disabled = Appearance(isLoading: false, isEnabled: false)
        XCTAssertFalse(disabled.acceptsTaps)
        XCTAssertEqual(disabled.opacity, Appearance.disabledOpacity)
        XCTAssertTrue(disabled.showsContent, "A disabled button still shows its title.")
        XCTAssertFalse(disabled.showsSpinner)
        XCTAssertEqual(disabled.accessibilityValue, "")
    }

    func testDisabledWinsOverLoadingForTheDim() {
        let both = Appearance(isLoading: true, isEnabled: false)
        XCTAssertEqual(both.opacity, Appearance.disabledOpacity)
        XCTAssertFalse(both.acceptsTaps)
        XCTAssertTrue(both.showsSpinner)
        XCTAssertEqual(both.accessibilityValue, "Loading")
    }

    func testOpacitiesStayLegible() {
        XCTAssertGreaterThanOrEqual(Appearance.disabledOpacity, 0.4, "Disabled text must still be readable.")
        XCTAssertLessThan(Appearance.loadingOpacity, 1)
    }

    // MARK: - Sizes

    func testSizeHeightsAreMinimumsInOrder() {
        XCTAssertEqual(DSButtonSize.small.height, 36)
        XCTAssertEqual(DSButtonSize.medium.height, 44)
        XCTAssertEqual(DSButtonSize.large.height, 52)
        XCTAssertGreaterThanOrEqual(DSButtonSize.medium.height, 44, "The default button is a full tap target.")
    }

    func testSizesUseTheButtonTextStyles() {
        XCTAssertEqual(DSButtonSize.small.textStyle, .buttonSmall)
        XCTAssertEqual(DSButtonSize.medium.textStyle, .button)
        XCTAssertEqual(DSButtonSize.large.textStyle, .button)
    }

    func testButtonTextStylesScaleWithDynamicType() {
        // `.dsFont(_:)` scales relative to these; a fixed style would stay put.
        XCTAssertEqual(DSTextStyle.button.textStyle, .subheadline)
        XCTAssertEqual(DSTextStyle.buttonSmall.textStyle, .footnote)
    }

    // MARK: - Construction

    @MainActor
    func testEveryVariantAndStateBuilds() {
        let variants: [DSButtonVariant] = [.primary, .secondary, .outline, .ghost, .destructive]
        let sizes: [DSButtonSize] = [.small, .medium, .large]
        for variant in variants {
            for size in sizes {
                for isLoading in [false, true] {
                    let button = DSButton("Pay", variant: variant, size: size, icon: "creditcard", isLoading: isLoading) { }
                    _ = button.body
                }
            }
        }
    }
}
