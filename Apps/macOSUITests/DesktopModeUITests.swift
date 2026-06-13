//
//  DesktopModeUITests.swift
//  SwiftMatrixUITests
//
//  Drives the macOS dev app through XCUITest to verify two things the
//  unit tests can't reach because they're pure AppKit window behavior:
//    1. Desktop Mode removes window decoration (no close button → borderless).
//    2. The right-click "Quit SwiftMatrix" item is reachable in every mode,
//       including Desktop Mode where the traffic lights are gone and the
//       context menu is the only on-window exit affordance.
//
//  Desktop Mode is entered at launch via the SWIFTMATRIX_LAUNCH_MODE env
//  hook — it is otherwise only reachable through the right-click menu, which
//  a test can't open until the window already exists.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import XCTest

final class DesktopModeUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Normal launch: the window carries a close button, and a right-click on
    /// the rain surfaces "Quit SwiftMatrix".
    func testNormalMode_rightClickHasQuit() {
        let app = XCUIApplication()
        app.launch()

        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 5), "rain window never appeared")
        XCTAssertTrue(window.buttons[XCUIIdentifierCloseWindow].exists,
                      "normal-mode window should have a close button")

        window.rightClick()
        XCTAssertTrue(app.menuItems["Quit SwiftMatrix"].waitForExistence(timeout: 2),
                      "right-click menu is missing Quit SwiftMatrix")
    }

    /// Desktop Mode (entered via the launch hook): the window is borderless
    /// (no close button), and a right-click still surfaces "Quit SwiftMatrix"
    /// — the escape hatch once the traffic lights are gone.
    func testDesktopMode_isBorderlessAndRightClickHasQuit() {
        let app = XCUIApplication()
        app.launchEnvironment["SWIFTMATRIX_LAUNCH_MODE"] = "desktop"
        app.launch()

        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 5), "rain window never appeared")
        XCTAssertFalse(window.buttons[XCUIIdentifierCloseWindow].exists,
                       "Desktop Mode window should be borderless (no close button)")

        window.rightClick()
        XCTAssertTrue(app.menuItems["Quit SwiftMatrix"].waitForExistence(timeout: 2),
                      "right-click menu is missing Quit SwiftMatrix in Desktop Mode")
    }
}
