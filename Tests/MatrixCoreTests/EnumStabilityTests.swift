//
//  EnumStabilityTests.swift
//  MatrixCoreTests
//
//  Pins the rawValue strings and color values of MatrixMode and ColorPreset.
//  These end up in UserDefaults keys, so any rename silently breaks persisted
//  preferences on existing installs.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import XCTest
@testable import MatrixCore

final class EnumStabilityTests: XCTestCase {

    // MARK: MatrixMode

    func testMatrixMode_rawValuesAreStable() {
        // Regression lock: existing installs persist these exact strings.
        // Changing a case name without a migration will silently reset users
        // to the default mode on next launch.
        XCTAssertEqual(MatrixMode.matrix.rawValue,  "matrix")
        XCTAssertEqual(MatrixMode.dna.rawValue,     "dna")
        XCTAssertEqual(MatrixMode.binary.rawValue,  "binary")
        XCTAssertEqual(MatrixMode.hex.rawValue,     "hex")
        XCTAssertEqual(MatrixMode.decimal.rawValue, "decimal")
        XCTAssertEqual(MatrixMode.ascii.rawValue,   "ascii")
    }

    func testMatrixMode_allCasesCount() {
        XCTAssertEqual(MatrixMode.allCases.count, 6)
    }

    func testMatrixMode_displayNamesNonEmpty() {
        for mode in MatrixMode.allCases {
            XCTAssertFalse(mode.displayName.isEmpty, "\(mode) has empty displayName")
        }
    }

    func testMatrixMode_encodingMapsConsistently() {
        // Every mode should resolve to the GlyphAtlas encoding the runtime
        // expects. This catches the easy mistake of e.g. binary → hexEncoding.
        XCTAssertEqual(MatrixMode.matrix.encoding,  GlyphAtlas.matrixEncoding)
        XCTAssertEqual(MatrixMode.dna.encoding,     GlyphAtlas.dnaEncoding)
        XCTAssertEqual(MatrixMode.binary.encoding,  GlyphAtlas.binaryEncoding)
        XCTAssertEqual(MatrixMode.hex.encoding,     GlyphAtlas.hexEncoding)
        XCTAssertEqual(MatrixMode.decimal.encoding, GlyphAtlas.decimalEncoding)
        XCTAssertEqual(MatrixMode.ascii.encoding,   GlyphAtlas.asciiEncoding)
    }

    // MARK: ColorPreset

    func testColorPreset_rawValuesAreStable() {
        XCTAssertEqual(ColorPreset.green.rawValue,  "green")
        XCTAssertEqual(ColorPreset.amber.rawValue,  "amber")
        XCTAssertEqual(ColorPreset.orange.rawValue, "orange")
        XCTAssertEqual(ColorPreset.cyan.rawValue,   "cyan")
        XCTAssertEqual(ColorPreset.red.rawValue,    "red")
        XCTAssertEqual(ColorPreset.white.rawValue,  "white")
        XCTAssertEqual(ColorPreset.purple.rawValue, "purple")
        XCTAssertEqual(ColorPreset.blue.rawValue,   "blue")
    }

    func testColorPreset_allCasesCount() {
        XCTAssertEqual(ColorPreset.allCases.count, 8)
    }

    func testColorPreset_displayNamesNonEmpty() {
        for preset in ColorPreset.allCases {
            XCTAssertFalse(preset.displayName.isEmpty, "\(preset) has empty displayName")
        }
    }

    func testColorPreset_componentsInUnitRange() {
        for preset in ColorPreset.allCases {
            let c = preset.color
            XCTAssertGreaterThanOrEqual(c.red,   0)
            XCTAssertLessThanOrEqual(c.red,     1)
            XCTAssertGreaterThanOrEqual(c.green, 0)
            XCTAssertLessThanOrEqual(c.green,   1)
            XCTAssertGreaterThanOrEqual(c.blue,  0)
            XCTAssertLessThanOrEqual(c.blue,    1)
            XCTAssertEqual(c.alpha, 1.0, "\(preset) alpha != 1")
        }
    }

    func testColorPreset_exactValuesAreRegressionLocked() {
        // Snapshot the values so accidental tweaks to ColorPreset.swift get
        // flagged. If you intentionally adjust a preset, update both here
        // and the source file in the same commit.
        XCTAssertEqual(ColorPreset.green.color,  RGBColor(red: 0.00, green: 0.67, blue: 0.00))
        XCTAssertEqual(ColorPreset.amber.color,  RGBColor(red: 1.00, green: 0.75, blue: 0.00))
        XCTAssertEqual(ColorPreset.orange.color, RGBColor(red: 1.00, green: 0.45, blue: 0.05))
        XCTAssertEqual(ColorPreset.cyan.color,   RGBColor(red: 0.00, green: 0.80, blue: 1.00))
        XCTAssertEqual(ColorPreset.red.color,    RGBColor(red: 0.88, green: 0.10, blue: 0.10))
        XCTAssertEqual(ColorPreset.white.color,  RGBColor(red: 0.80, green: 0.80, blue: 0.80))
        XCTAssertEqual(ColorPreset.purple.color, RGBColor(red: 0.75, green: 0.25, blue: 1.00))
        XCTAssertEqual(ColorPreset.blue.color,   RGBColor(red: 0.25, green: 0.50, blue: 1.00))
    }
}
