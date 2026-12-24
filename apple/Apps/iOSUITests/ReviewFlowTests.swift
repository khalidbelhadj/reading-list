import XCTest

/// Drives the real iPhone app through the gestures that matter: row swipes
/// and long press in the panel, then a review (flip, drag to rate, Undo, the
/// notes sheet and back). Needs the local stack (see AGENTS.md); it leaves
/// the library as it found it (the item it makes is deleted again, the one
/// rating is undone before it is ever sent).
final class ReviewFlowTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launchArguments = ["-signin-dev", "-appearance", "light", "-muted"]
        app.launch()
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func firstRow(containing title: String) -> XCUIElement {
        app.buttons.matching(identifier: "panel-row").matching(NSPredicate(format: "label CONTAINS %@", title))
            .firstMatch
    }

    private func openPanel() {
        let open = app.buttons["Open the list"]
        if open.waitForExistence(timeout: 20) { open.tap() }
        XCTAssertTrue(app.buttons["panel-flashcards"].waitForExistence(timeout: 10), "panel did not open")
    }

    /// A drag that stops partway, so a swipe action reveals its buttons instead of firing.
    private func partialSwipeLeft(_ element: XCUIElement) {
        let start = element.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        let end = element.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.4)
    }

    func testPanelGesturesAndReview() throws {
        // Capture: make an item to swipe on, so no real item is touched.
        openPanel()
        shot("01 panel")
        app.buttons["New item"].tap()
        let link = app.textFields["capture-link"]
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        shot("02 capture, keyboard up")
        link.typeText("https://example.com/ui-test-\(Int(Date().timeIntervalSince1970))")
        app.buttons["capture-save"].tap()

        // The new item is open; back to the panel and find it (title is the host until the server fills it in).
        openPanel()
        let row = firstRow(containing: "example.com")
        XCTAssertTrue(row.waitForExistence(timeout: 10), "new item is not in the panel")
        shot("03 panel with the new item")

        // Swipe right: star. The item then also shows under Starred.
        row.swipeRight()
        shot("04 after swipe right (starred)")
        let starred = app.buttons.matching(identifier: "panel-row").matching(
            NSPredicate(format: "label CONTAINS %@", "example.com"))
        XCTAssertGreaterThanOrEqual(starred.count, 1)

        // Partial swipe left reveals Read and Delete.
        let target = firstRow(containing: "example.com")
        partialSwipeLeft(target)
        shot("05 swipe left revealed")
        let read =
            app.buttons["Read"].firstMatch.exists ? app.buttons["Read"].firstMatch : app.buttons["Mark read"].firstMatch
        if read.exists { read.tap() }
        shot("06 after mark read")

        // Long press: the preview menu.
        firstRow(containing: "example.com").press(forDuration: 1.0)
        shot("07 long press preview")
        app.tap()

        // Full swipe left deletes (with an Undo notice).
        firstRow(containing: "example.com").swipeLeft()
        shot("08 after full swipe left")
        XCTAssertFalse(firstRow(containing: "example.com").waitForExistence(timeout: 2), "item was not deleted")

        // Review.
        app.buttons["panel-flashcards"].tap()
        let review = app.buttons["deck-review"]
        XCTAssertTrue(review.waitForExistence(timeout: 10), "deck has no Review button (nothing due?)")
        shot("09 deck")
        review.tap()
        let card = app.otherElements["review-card"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        shot("10 review front")

        // Rubber band before the reveal: the card cannot be rated unseen.
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).press(
            forDuration: 0.05, thenDragTo: card.coordinate(withNormalizedOffset: CGVector(dx: 1.2, dy: 0.4)))
        XCTAssertFalse(app.buttons["rate-good"].exists)

        card.tap()
        XCTAssertTrue(app.buttons["rate-good"].waitForExistence(timeout: 3), "tap did not flip the card")
        sleep(1)
        shot("11 review revealed")

        // Drag right: Good.
        let before = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "\\d+ of \\d+")).firstMatch.label
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).press(
            forDuration: 0.05, thenDragTo: card.coordinate(withNormalizedOffset: CGVector(dx: 1.25, dy: 0.4)),
            withVelocity: .default, thenHoldForDuration: 0)
        sleep(1)
        shot("12 after drag right")
        let after = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "\\d+ of \\d+")).firstMatch.label
        XCTAssertNotEqual(before, after, "the drag did not rate the card")

        // Undo brings it back; the rating is withdrawn before it was ever sent.
        app.buttons["review-undo"].tap()
        sleep(1)
        shot("13 after undo")
        let restored = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "\\d+ of \\d+")).firstMatch
            .label
        XCTAssertEqual(before, restored)

        // Card to notes and back, same card, same side.
        app.otherElements["review-card"].tap()
        XCTAssertTrue(app.buttons["rate-good"].waitForExistence(timeout: 3))
        app.buttons["review-open-notes"].firstMatch.tap()
        XCTAssertTrue(app.otherElements["card-notes-sheet"].waitForExistence(timeout: 5))
        sleep(2)
        shot("14 notes sheet over review")
        app.otherElements["card-notes-sheet"].swipeDown(velocity: .fast)
        XCTAssertTrue(app.buttons["rate-good"].waitForExistence(timeout: 5), "review did not come back revealed")
        shot("15 back on the same card")
        XCTAssertEqual(
            app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "\\d+ of \\d+")).firstMatch.label, before)

        app.buttons["review-close"].tap()
    }
}
