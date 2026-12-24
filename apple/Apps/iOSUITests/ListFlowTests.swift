import XCTest

/// Drives lists on the real iPhone app: a swipe to the picker, a new list
/// typed there, its group in the panel, the reorder sheet, its page, and
/// deleting it. Needs the local stack (see AGENTS.md) and leaves the library
/// as it found it, except that it ends grouped by date.
final class ListFlowTests: XCTestCase {
    private let app = XCUIApplication()
    private let listName = "UI test \(Int(Date().timeIntervalSince1970) % 100_000)"

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launchArguments = ["-signin-dev", "-appearance", "light", "-muted"]
        // A server on another port, for a worktree: TEST_RUNNER_RL_API_BASE=…
        if let base = ProcessInfo.processInfo.environment["RL_API_BASE"] {
            app.launchEnvironment["RL_API_BASE"] = base
        }
        app.launch()
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func openPanel() {
        let open = app.buttons["Open the list"]
        if open.waitForExistence(timeout: 20) { open.tap() }
        XCTAssertTrue(app.buttons["panel-flashcards"].waitForExistence(timeout: 10), "panel did not open")
    }

    private func group(by choice: String) {
        openPanel()
        app.buttons["panel-all-items"].tap()
        let menu = app.buttons["Group and sort"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        menu.tap()
        shot("00 view menu")
        // "Group by" may open as a submenu of its own.
        let submenu = app.buttons["Group by"].firstMatch
        if submenu.waitForExistence(timeout: 2) { submenu.tap() }
        let option = app.buttons[choice].firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 5), "no \(choice) in the menu: \(app.debugDescription)")
        option.tap()
    }

    private func headers() -> XCUIElementQuery { app.buttons.matching(identifier: "list-header") }

    private func header(_ title: String) -> XCUIElement {
        headers().matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    func testMakeReorderAndDeleteAList() throws {
        group(by: "List")
        openPanel()

        // Swipe right part way: Star and Lists. The picker makes the list and puts the item in it.
        // An item: a starred list is a row too, with no Lists of its own.
        let rows = app.buttons.matching(identifier: "panel-row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5))
        let lists = headers().allElementsBoundByIndex.map(\.label)
        let row = try XCTUnwrap(
            rows.allElementsBoundByIndex.first { row in !lists.contains { $0.hasPrefix(row.label) } })
        let itemTitle = row.label
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).press(
            forDuration: 0.05, thenDragTo: row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
            withVelocity: .slow, thenHoldForDuration: 0.4)
        shot("01 swipe right")
        app.buttons["Lists"].firstMatch.tap()
        let field = app.textFields.element(boundBy: app.textFields.count - 1)
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(listName)
        shot("02 naming a new list")
        app.buttons["New list “\(listName)”"].tap()
        XCTAssertTrue(
            app.buttons[listName].firstMatch.waitForExistence(timeout: 5), "the new list is not in the picker")
        XCTAssertTrue(app.buttons[listName].firstMatch.isSelected, "the item is not in the new list")
        shot("03 ticked")
        app.buttons["Done"].tap()

        // The reorder sheet, from any list's menu: drag the new one, which is last, to the top.
        XCTAssertTrue(headers().firstMatch.waitForExistence(timeout: 5))
        for _ in 0..<4 where !headers().firstMatch.isHittable { app.swipeUp() }
        headers().firstMatch.press(forDuration: 1.0)
        shot("04 a list's menu")
        app.buttons["Reorder lists"].tap()
        XCTAssertTrue(app.staticTexts["Reorder lists"].waitForExistence(timeout: 5))
        sleep(1)
        let handles = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Reorder'"))
        let grips =
            handles.count > 0 ? handles : app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reorder'"))
        if grips.count > 1 {
            grips.element(boundBy: grips.count - 1).press(
                forDuration: 0.6, thenDragTo: grips.element(boundBy: 0), withVelocity: .slow,
                thenHoldForDuration: 0.5)
        }
        shot("05 reordered")
        app.buttons["Done"].tap()
        sleep(1)
        XCTAssertTrue(headers().firstMatch.label.hasPrefix(listName), "the list did not move to the top")
        shot("06 first in the panel")

        // Its page has the item; deleting the list leaves the item.
        header(listName).tap()
        XCTAssertTrue(app.buttons["list-color"].waitForExistence(timeout: 5))
        sleep(1)
        shot("07 the list's page")
        app.buttons["list-color"].tap()
        sleep(1)
        shot("08 colours")
        app.buttons["Pink"].tap()
        sleep(1)
        shot("09 pink")
        app.buttons["Item menu"].tap()
        app.buttons["Delete list"].tap()
        shot("10 confirm")
        app.alerts.buttons["Delete"].tap()
        openPanel()
        XCTAssertFalse(header(listName).waitForExistence(timeout: 2), "the list is still there")
        XCTAssertTrue(
            app.buttons.matching(identifier: "panel-row").matching(NSPredicate(format: "label == %@", itemTitle))
                .firstMatch.exists, "the item went with its list")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        group(by: "Date")
    }
}
