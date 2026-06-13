//
//  AcknowledgementsTests.swift
//  MatrixCoreTests
//
//  Make sure the bundled notices file is wired up correctly so the in-app
//  Credits surfaces don't silently show the fallback text. Spot-checks the
//  presence of the third-party attributions a reviewer would look for.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import XCTest
@testable import MatrixCore

final class AcknowledgementsTests: XCTestCase {

    func testText_isNonEmpty() {
        XCTAssertFalse(Acknowledgements.text.isEmpty)
    }

    func testText_isNotTheFallback() {
        // The fallback string starts with "Third-party notices unavailable."
        // If we see that, the resource didn't load — verify Bundle.module is
        // wired up and matrix1.png is not the only Resource.
        XCTAssertFalse(Acknowledgements.text.hasPrefix("Third-party notices unavailable"))
    }

    func testText_includesOwnCopyright() {
        // The acknowledgements surface is the user-visible home of the
        // project's own copyright line, not just the third-party ones.
        XCTAssertTrue(Acknowledgements.text.contains("© 2026 Steven Berstler"),
                      "Bundled NOTICES is missing the SwiftMatrix copyright line")
    }

    func testText_mentionsGauchoBSD() {
        // BSD-3 clause 1 requires the copyright notice be visible. The bundled
        // notices include the full BSD block from upstream Gaucho.
        XCTAssertTrue(Acknowledgements.text.contains("Gaucho"))
        XCTAssertTrue(Acknowledgements.text.contains("BSD 3-Clause"))
    }

    func testText_mentionsXScreenSaver() {
        // xmatrix.c attribution + permission paragraph.
        XCTAssertTrue(Acknowledgements.text.contains("xscreensaver"))
        XCTAssertTrue(Acknowledgements.text.contains("Jamie Zawinski"))
    }

    func testText_pinsXmatrixYearRange() {
        // Phase 7 follow-up: we pinned the year range to 1999-2018. If this
        // breaks, either the bundled NOTICES drifted away from the root copy
        // or the upstream attribution was edited without resyncing.
        XCTAssertTrue(Acknowledgements.text.contains("1999-2018"),
                      "Bundled NOTICES no longer contains the pinned 1999-2018 xmatrix.c year range")
    }
}
