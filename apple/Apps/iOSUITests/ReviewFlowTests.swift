import XCTest

/// Drives the real iPhone app through the gestures that matter: row swipes
/// and long press in the panel, then a review (reveal, drag to rate, Undo, the
/// notes and back). Needs the local stack (see AGENTS.md); it leaves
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

    func testPanelGestures() throws {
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
    }

    func testReview() throws {
        openPanel()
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
        XCTAssertTrue(app.buttons["rate-good"].waitForExistence(timeout: 3), "tap did not show the answer")
        sleep(1)
        shot("11 review revealed")

        // Drag right: Good.
        let before = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "\\d+ left")).firstMatch.label
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).press(
            forDuration: 0.05, thenDragTo: card.coordinate(withNormalizedOffset: CGVector(dx: 1.25, dy: 0.4)),
            withVelocity: .default, thenHoldForDuration: 0)
        sleep(1)
        shot("12 after drag right")
        let after = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "\\d+ left")).firstMatch.label
        XCTAssertNotEqual(before, after, "the drag did not rate the card")

        // Undo brings it back; the rating is withdrawn before it was ever sent.
        app.buttons["review-undo"].tap()
        sleep(1)
        shot("13 after undo")
        let restored = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "\\d+ left")).firstMatch
            .label
        XCTAssertEqual(before, restored)

        // Card to notes and back, same card, same side.
        app.otherElements["review-card"].tap()
        XCTAssertTrue(app.buttons["rate-good"].waitForExistence(timeout: 3))
        app.buttons["review-open-notes"].firstMatch.tap()
        XCTAssertTrue(app.buttons["review-return"].waitForExistence(timeout: 5))
        sleep(1)
        shot("14 the card in its notes")
        app.buttons["review-return"].tap()
        XCTAssertTrue(app.buttons["review-return"].waitForNonExistence(timeout: 5), "the notes did not close")
        XCTAssertTrue(app.buttons["rate-good"].waitForExistence(timeout: 5), "review did not come back revealed")
        shot("15 back on the same card")
        XCTAssertEqual(
            app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "\\d+ left")).firstMatch.label, before)

        // Edit opens the notes with the caret in the card; a swipe from the edge goes back.
        app.buttons["review-edit"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "Edit did not start editing")
        sleep(1)
        shot("16 editing the card")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.3)).press(
            forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.3)))
        XCTAssertTrue(app.buttons["review-return"].waitForNonExistence(timeout: 5), "the edge swipe did not go back")
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        shot("17 back from editing")

        app.buttons["review-close"].tap()
    }

    /// A long card scrolls under the finger and still rates sideways. It is practice, so
    /// nothing is scheduled.
    func testLongCardScrollsAndSwipes() throws {
        app.terminate()
        app.launchArguments += ["-screen", "review:longest"]
        app.launch()
        let card = app.otherElements["review-card"]
        XCTAssertTrue(card.waitForExistence(timeout: 20))
        let count = app.staticTexts["review-count"].label
        let top = card.frame.minY
        let middle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
        middle.press(
            forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.3)))
        sleep(1)
        shot("20 long card scrolled")
        XCTAssertLessThan(card.frame.minY, top - 50, "the long card did not scroll")
        XCTAssertEqual(app.staticTexts["review-count"].label, count, "scrolling rated the card")

        // Into its notes and back from part way down.
        app.buttons["review-notes"].tap()
        XCTAssertTrue(app.buttons["review-return"].waitForExistence(timeout: 5))
        sleep(1)
        shot("22 long card in its notes")
        app.buttons["review-return"].tap()
        XCTAssertTrue(app.buttons["review-return"].waitForNonExistence(timeout: 5))
        shot("23 long card back")

        app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).press(
            forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)))
        sleep(1)
        shot("21 long card rated")
        XCTAssertFalse(app.staticTexts[count].exists, "a sideways drag did not rate the long card")
    }
}
