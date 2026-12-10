import XCTest

/// Every recording stage launches, renders and keeps running, in light and dark.
///
/// The list comes from `Stage.allCases` (the app's own `Stage.swift` is compiled
/// into this target), so a new component is covered the moment it gets a stage.
/// Each launch attaches a screenshot; CI uploads them as the
/// `gallery-screenshots` artifact for a visual check of the PR.
///
/// `VELVET_STAGES` (comma-separated stage names) narrows the run to those stages.
/// CI sets it from `scripts/ci-scope.py` so a PR that touches one component does
/// not launch all of them; xcodebuild forwards `TEST_RUNNER_VELVET_STAGES` to the
/// runner as `VELVET_STAGES`. Unset or empty runs every stage.
final class StageSmokeTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true   // report every broken stage, not just the first
    }

    /// The stages named in `VELVET_STAGES`, or all of them when it is unset or empty.
    private func stagesUnderTest() -> [Stage] {
        let raw = ProcessInfo.processInfo.environment["VELVET_STAGES"] ?? ""
        let names = raw.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard !names.isEmpty else { return Stage.allCases }

        // A typo would otherwise silently test nothing, so fail loudly.
        let unknown = names.filter { Stage(rawValue: $0) == nil }
        XCTAssertTrue(
            unknown.isEmpty,
            "VELVET_STAGES names unknown stage(s): \(unknown.joined(separator: ", ")). Valid: \(Stage.allCases.map(\.rawValue).joined(separator: ", "))."
        )
        return names.compactMap { Stage(rawValue: $0) }
    }

    @MainActor
    func testEveryStageLaunchesInLightAndDark() {
        for stage in stagesUnderTest() {
            for scheme in StageLauncher.Scheme.allCases {
                XCTContext.runActivity(named: "\(stage.rawValue) · \(scheme.rawValue)") { _ in
                    let app = StageLauncher.launch(stage.rawValue, scheme: scheme)
                    StageLauncher.settle()
                    XCTAssertEqual(
                        app.state, .runningForeground,
                        "\(stage.rawValue) (\(scheme.rawValue)) crashed or left the foreground."
                    )
                    StageLauncher.attachScreenshot(app, named: "\(stage.rawValue)-\(scheme.rawValue)", to: self)
                    app.terminate()
                }
            }
        }
    }
}
