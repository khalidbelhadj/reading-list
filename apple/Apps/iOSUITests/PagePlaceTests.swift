import XCTest

/// Drives All items on the real iPhone app: opening an item and coming back finds the
/// list scrolled where it was, and the search still there. Needs the local stack (see AGENTS.md).
final class PagePlaceTests: XCTestCase {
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

    private var field: XCUIElement { app.textFields["Search items"] }

    private func openAllItems() {
        let open = app.buttons["Open the list"]
        XCTAssertTrue(open.waitForExistence(timeout: 20))
        open.tap()
        let allItems = app.buttons["panel-all-items"]
        XCTAssertTrue(allItems.waitForExistence(timeout: 10), "panel did not open")
        allItems.tap()
        // The panel stays under the page, so wait for the page to be back over it.
        let isBack = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: field)
        wait(for: [isBack], timeout: 5)
        sleep(1)
    }

    func testAllItemsKeepsItsScrollAndSearch() throws {
        openAllItems()
        field.tap()
        field.typeText("the")
        app.swipeUp()
        app.swipeUp()
        sleep(1)

        // A row in the middle of the screen, clear of the bars.
        let cells = app.cells.allElementsBoundByIndex
        let inTheMiddle = cells.first { $0.frame.minY > 300 && $0.isHittable && $0.buttons.count > 0 }
        let row = try XCTUnwrap(inTheMiddle, "no row to open")
        let title = row.buttons.firstMatch.label
        let top = row.frame.minY
        row.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "the item did not open")

        openAllItems()
        XCTAssertEqual(field.value as? String, "the")
        let tops = app.cells.containing(NSPredicate(format: "label == %@", title)).allElementsBoundByIndex
            .map(\.frame.minY)
        XCTAssertTrue(tops.contains { abs($0 - top) < 2 }, "\(title) was at \(top), now at \(tops)")
    }
}
