import XCTest

/// Holding a list's name on the real iPhone app: its menu, and moving on from there, the drag
/// that lifts the group among the others. Needs the local stack with two lists or more, and
/// the panel grouped by list. Puts the order back.
final class ListDragTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launchArguments = ["-signin-dev", "-appearance", "light", "-muted", "-screen", "panel"]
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

    /// Not their chevrons, which share the identifier.
    private var headers: XCUIElementQuery {
        app.buttons.matching(identifier: "list-header")
            .matching(NSPredicate(format: "NOT label BEGINSWITH 'Fold' AND NOT label BEGINSWITH 'Unfold'"))
    }

    func testMenu() throws {
        XCTAssertTrue(headers.firstMatch.waitForExistence(timeout: 20))
        sleep(1)
        shot("panel")
        headers.firstMatch.press(forDuration: 1.0)
        sleep(1)
        shot("menu")
        app.buttons["New list"].tap()
        sleep(2)
        shot("new-list")
        app.buttons["list-color"].tap()
        sleep(1)
        shot("new-list-colours")
        app.buttons["Pink"].tap()
        // Left unnamed, it goes.
        app.buttons["Open the list"].tap()
        let row = app.buttons.matching(identifier: "panel-row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        sleep(2)
    }

    private func hold(_ from: XCUIElement, dragTo offset: CGVector, name: String) {
        let start = from.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
        start.press(
            forDuration: 0.9, thenDragTo: start.withOffset(offset), withVelocity: 160, thenHoldForDuration: 0.8)
        shot(name)
    }

    func testDragInPanel() throws {
        XCTAssertTrue(headers.firstMatch.waitForExistence(timeout: 20))
        sleep(1)
        let first = headers.element(boundBy: 0).label
        let second = headers.element(boundBy: 1).label
        hold(headers.element(boundBy: 0), dragTo: CGVector(dx: 20, dy: 170), name: "dropped")
        sleep(1)
        shot("settled")
        XCTAssertEqual(headers.element(boundBy: 0).label, second, "the list did not move")
        hold(headers.element(boundBy: 1), dragTo: CGVector(dx: -10, dy: -220), name: "back")
        sleep(1)
        XCTAssertEqual(headers.element(boundBy: 0).label, first, "the list did not go back")
        XCTAssertFalse(app.buttons["Reorder lists"].exists, "the menu stayed open")
    }

    /// Out and back within the header: a drag, not a tap that opens the list.
    func testShortDragOpensNothing() throws {
        XCTAssertTrue(headers.firstMatch.waitForExistence(timeout: 20))
        sleep(1)
        let header = headers.element(boundBy: 0)
        let start = header.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        start.press(
            forDuration: 0.36, thenDragTo: start.withOffset(CGVector(dx: 40, dy: 4)), withVelocity: 200,
            thenHoldForDuration: 0.2)
        sleep(1)
        shot("after-short-drag")
        XCTAssertTrue(app.buttons["panel-flashcards"].isHittable, "the list opened")
        header.tap()
        XCTAssertTrue(app.buttons["list-color"].waitForExistence(timeout: 5), "a tap no longer opens the list")
    }

    func testSwipes() throws {
        XCTAssertTrue(headers.firstMatch.waitForExistence(timeout: 20))
        sleep(1)
        func swipe(_ header: XCUIElement, from: CGFloat, to: CGFloat) {
            header.coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.5)).press(
                forDuration: 0.05,
                thenDragTo: header.coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.5)),
                withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        swipe(headers.element(boundBy: 0), from: 0.1, to: 0.45)
        shot("swipe-right")
        swipe(headers.element(boundBy: 1), from: 0.9, to: 0.55)
        shot("swipe-left")
        app.buttons["Delete"].firstMatch.tap()
        XCTAssertTrue(app.alerts.buttons["Delete"].waitForExistence(timeout: 5), "it did not ask first")
        shot("asks")
        app.alerts.buttons["Cancel"].tap()
        XCTAssertTrue(headers.element(boundBy: 1).exists)
    }

    func testDragInAllItems() throws {
        app.terminate()
        app.launchArguments[app.launchArguments.count - 1] = "items"
        app.launch()
        XCTAssertTrue(headers.firstMatch.waitForExistence(timeout: 20))
        sleep(1)
        // Not the panel's, which waits off the screen's edge.
        func shown() -> [XCUIElement] {
            headers.allElementsBoundByIndex.filter { $0.frame.minX >= 0 && $0.frame.minY > 100 }
        }
        for _ in 0..<6 where (shown().first?.frame.minY ?? 900) > 300 { app.swipeUp(velocity: 300) }
        sleep(1)
        let title = shown()[0].label
        // Moved on before the menu opens.
        let start = shown()[0].coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
        start.press(
            forDuration: 0.4, thenDragTo: start.withOffset(CGVector(dx: 30, dy: 260)), withVelocity: 160,
            thenHoldForDuration: 1)
        shot("page-dropped")
        sleep(1)
        XCTAssertNotEqual(shown()[0].label, title, "the list did not move")
        hold(shown()[1], dragTo: CGVector(dx: -10, dy: -400), name: "page-back")
        sleep(1)
        XCTAssertEqual(shown()[0].label, title, "the list did not go back")
    }
}
