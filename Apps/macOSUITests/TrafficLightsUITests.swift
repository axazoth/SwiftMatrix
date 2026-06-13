//
//  TrafficLightsUITests.swift
//  SwiftMatrixUITests
//
//  Regression coverage for the hover-to-reveal traffic lights. The window
//  uses `.fullSizeContentView` + a transparent titlebar; if that style is
//  ever flipped on after the window exists (instead of being declared in
//  the storyboard), AppKit re-adds the content view *above* the titlebar
//  container and the buttons — still visible to the AX hierarchy — stop
//  being hittable: every click falls through to the rain's drag handler.
//  `isHittable` catches exactly that regression; the click-to-close case
//  proves the button actually works end to end.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import XCTest

final class TrafficLightsUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launchInDockMode() -> XCUIApplication {
        let app = XCUIApplication()
        // Argument-domain override: the test must run with a Dock presence
        // regardless of any persisted menu-bar (accessory) preference —
        // accessory-mode AX hierarchies resolve windows unreliably.
        app.launchArguments += ["-hostPresence", "dock"]
        app.launch()
        return app
    }

    /// The close button must be hittable — not merely present in the AX
    /// tree. (A view z-ordered above the titlebar leaves the button
    /// existing but unclickable.)
    func testCloseButton_isHittable() {
        let app = launchInDockMode()
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 5), "rain window never appeared")

        let close = window.buttons[XCUIIdentifierCloseWindow]
        XCTAssertTrue(close.exists, "close button missing from titlebar")
        // Hover the window so the fade-in runs before judging hittability.
        window.hover()
        XCTAssertTrue(close.isHittable,
                      "close button exists but is not hittable — is something z-ordered above the titlebar?")
    }

    /// Clicking the (hover-revealed) close button must actually close the
    /// rain window.
    func testCloseButton_clickClosesWindow() {
        let app = launchInDockMode()
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 5), "rain window never appeared")

        window.hover()
        let close = window.buttons[XCUIIdentifierCloseWindow]
        XCTAssertTrue(close.waitForExistence(timeout: 2))
        close.click()

        let gone = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: gone, object: window)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 5), .completed,
                       "window still open after clicking the close button")
    }
}
