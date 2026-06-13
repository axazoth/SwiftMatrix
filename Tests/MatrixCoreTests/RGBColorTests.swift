//
//  RGBColorTests.swift
//  MatrixCoreTests
//
//  Pins the RGBColor public surface so platform layers can rely on the
//  documented contract: sRGB components in [0,1], alpha defaulting to 1,
//  Equatable, and a CGColor that preserves the components.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import XCTest
import CoreGraphics
@testable import MatrixCore

final class RGBColorTests: XCTestCase {

    func testInit_storesAllComponents() {
        let c = RGBColor(red: 0.1, green: 0.2, blue: 0.3, alpha: 0.4)
        XCTAssertEqual(c.red,   0.1, accuracy: 1e-6)
        XCTAssertEqual(c.green, 0.2, accuracy: 1e-6)
        XCTAssertEqual(c.blue,  0.3, accuracy: 1e-6)
        XCTAssertEqual(c.alpha, 0.4, accuracy: 1e-6)
    }

    func testInit_defaultsAlphaToOne() {
        let c = RGBColor(red: 0.5, green: 0.5, blue: 0.5)
        XCTAssertEqual(c.alpha, 1.0)
    }

    func testEquatable() {
        let a = RGBColor(red: 0.5, green: 0.5, blue: 0.5)
        let b = RGBColor(red: 0.5, green: 0.5, blue: 0.5)
        let c = RGBColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 0.5)
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
    }

    func testBlackConstant() {
        XCTAssertEqual(RGBColor.black, RGBColor(red: 0, green: 0, blue: 0, alpha: 1))
    }

    func testMatrixGreenConstant() {
        // Regression-lock: the "iconic" matrix green that the .saver defaults
        // to and that MatrixRenderer/GlyphAtlas use when no preset is set.
        // Changing this without updating the .saver / iOS / tvOS defaults
        // would cause silent visual drift on fresh installs.
        XCTAssertEqual(RGBColor.matrixGreen,
                       RGBColor(red: 0.00, green: 0.85, blue: 0.00, alpha: 1.0))
    }

    func testCodable_roundTrip() throws {
        let original = RGBColor(red: 0.123, green: 0.456, blue: 0.789, alpha: 0.987)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(RGBColor.self, from: data)
        XCTAssertEqual(decoded, original)
    }

    func testCGColor_isSRGBAndPreservesComponents() {
        let c = RGBColor(red: 0.25, green: 0.5, blue: 0.75, alpha: 0.5)
        let cg = c.cgColor
        XCTAssertEqual(cg.colorSpace?.name, CGColorSpace.sRGB)
        let components = cg.components ?? []
        XCTAssertEqual(components.count, 4)
        XCTAssertEqual(components[0], 0.25, accuracy: 1e-6)
        XCTAssertEqual(components[1], 0.5,  accuracy: 1e-6)
        XCTAssertEqual(components[2], 0.75, accuracy: 1e-6)
        XCTAssertEqual(components[3], 0.5,  accuracy: 1e-6)
    }

    func testClamped_passesUnitRangeValuesThrough() {
        let c = RGBColor(red: 0.1, green: 0.2, blue: 0.3, alpha: 0.4)
        XCTAssertEqual(c.clamped(), c)
    }

    func testClamped_clampsOutOfRangeComponents() {
        let c = RGBColor(red: 2.0, green: -1.0, blue: 0.5, alpha: 1e308)
        XCTAssertEqual(c.clamped(), RGBColor(red: 1, green: 0, blue: 0.5, alpha: 1))
    }

    func testClamped_mapsNaNToZero() {
        let c = RGBColor(red: .nan, green: 0.5, blue: .nan, alpha: .nan)
        XCTAssertEqual(c.clamped(), RGBColor(red: 0, green: 0.5, blue: 0, alpha: 0))
    }
}
