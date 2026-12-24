import XCTest

/// Drives the panel's search on the real iPhone app: Close search puts the
/// keyboard away and brings the panel back. Needs the local stack (see AGENTS.md).
final class SearchFlowTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launchArguments = ["-signin-dev", "-appearance", "light", "-muted"]
        // A server on another port, for a worktree: TEST_RUNNER_RL_API_BASE=…
        if let base = ProcessInfo.processInfo.environment["RL_API_BASE"] {
            app.launchEnvironment["RL_API_BASE"] = base
        }
        app.launch()
    }

    func testCloseSearchDismissesTheKeyboard() throws {
        let open = app.buttons["Open the list"]
        if open.waitForExistence(timeout: 20) { open.tap() }
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "no keyboard to dismiss")
        field.typeText("the")
        app.buttons["Close search"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "the keyboard stayed up")
        XCTAssertTrue(app.buttons["panel-new"].waitForExistence(timeout: 5), "the panel's buttons are not back")

        // It opens again.
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "search did not reopen")
    }
}
