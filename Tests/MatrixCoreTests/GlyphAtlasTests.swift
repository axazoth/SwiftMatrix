//
//  GlyphAtlasTests.swift
//  MatrixCoreTests
//
//  Encoding correctness, image-bounds safety, and SYSTEM FAILURE box palette
//  shape. Keeps the xmatrix-derived indexing pinned so a future refactor of
//  the atlas can't silently shift glyphs.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import XCTest
@testable import MatrixCore

final class GlyphAtlasTests: XCTestCase {

    // MARK: ASCII → atlas index

    func testAtlasIndex_forASCIIPrintable() {
        XCTAssertEqual(GlyphAtlas.atlasIndex(forASCII: " "), 0)
        XCTAssertEqual(GlyphAtlas.atlasIndex(forASCII: "!"), 1)
        XCTAssertEqual(GlyphAtlas.atlasIndex(forASCII: "0"), 16)
        XCTAssertEqual(GlyphAtlas.atlasIndex(forASCII: "9"), 25)
        XCTAssertEqual(GlyphAtlas.atlasIndex(forASCII: "A"), 33)
        XCTAssertEqual(GlyphAtlas.atlasIndex(forASCII: "Z"), 58)
        XCTAssertEqual(GlyphAtlas.atlasIndex(forASCII: "~"), 94)
    }

    func testAtlasIndex_outOfPrintableRange() {
        XCTAssertEqual(GlyphAtlas.atlasIndex(forASCII: "\u{01}"), 0)
        XCTAssertEqual(GlyphAtlas.atlasIndex(forASCII: "\t"), 0)
        XCTAssertEqual(GlyphAtlas.atlasIndex(forASCII: "\n"), 0)
        XCTAssertEqual(GlyphAtlas.atlasIndex(forASCII: "あ"), 0)
        XCTAssertEqual(GlyphAtlas.atlasIndex(forASCII: "🙂"), 0)
    }

    func testAtlasIndices_emptyString() {
        XCTAssertEqual(GlyphAtlas.atlasIndices(forString: ""), [])
    }

    func testAtlasIndices_systemFailure() {
        // The .saver/dev-app failure box uses exactly this glyph sequence; if
        // anything renumbers the atlas the box will draw garbage. Regression
        // lock: "SYSTEM FAILURE" → known atlas indices.
        let expected: [Int] = [
            51, 57, 51, 52, 37, 45, 0,           // S Y S T E M (space)
            38, 33, 41, 44, 53, 50, 37,          // F A I L U R E
        ]
        XCTAssertEqual(GlyphAtlas.atlasIndices(forString: "SYSTEM FAILURE"), expected)
    }

    // MARK: Encoding shape

    func testEncodings_areNonEmpty() {
        XCTAssertFalse(GlyphAtlas.matrixEncoding.isEmpty)
        XCTAssertFalse(GlyphAtlas.dnaEncoding.isEmpty)
        XCTAssertFalse(GlyphAtlas.binaryEncoding.isEmpty)
        XCTAssertFalse(GlyphAtlas.hexEncoding.isEmpty)
        XCTAssertFalse(GlyphAtlas.decimalEncoding.isEmpty)
        XCTAssertFalse(GlyphAtlas.asciiEncoding.isEmpty)
    }

    func testEncodings_allIndicesInAtlasBounds() {
        let upper = GlyphAtlas.cols * GlyphAtlas.rows
        for (name, enc) in [
            ("matrix",  GlyphAtlas.matrixEncoding),
            ("dna",     GlyphAtlas.dnaEncoding),
            ("binary",  GlyphAtlas.binaryEncoding),
            ("hex",     GlyphAtlas.hexEncoding),
            ("decimal", GlyphAtlas.decimalEncoding),
            ("ascii",   GlyphAtlas.asciiEncoding),
        ] {
            for idx in enc {
                XCTAssertGreaterThanOrEqual(idx, 0, "\(name) has negative index \(idx)")
                XCTAssertLessThan(idx, upper,      "\(name) has out-of-bounds index \(idx) (max \(upper - 1))")
            }
        }
    }

    func testBinaryEncoding_isJustZeroAndOne() {
        XCTAssertEqual(GlyphAtlas.binaryEncoding, [16, 17])
    }

    func testDecimalEncoding_isDigits() {
        XCTAssertEqual(GlyphAtlas.decimalEncoding, Array(16...25))
    }

    func testHexEncoding_isDigitsPlusAF() {
        XCTAssertEqual(GlyphAtlas.hexEncoding.count, 16)
        XCTAssertEqual(Array(GlyphAtlas.hexEncoding.prefix(10)), Array(16...25))
        XCTAssertEqual(Array(GlyphAtlas.hexEncoding.suffix(6)),  [33, 34, 35, 36, 37, 38])
    }

    // MARK: Atlas image loading

    func testAtlas_loadsForMultipleTargetColors() {
        // The recolor algorithm has different scale factors depending on the
        // dominant channel; smoke-test that all preset colors produce a valid
        // atlas (no crash, non-zero glyph dimensions, image() returns non-nil).
        for preset in ColorPreset.allCases {
            let atlas = GlyphAtlas(targetColor: preset.color)
            XCTAssertNotNil(atlas, "GlyphAtlas init failed for preset \(preset)")
            XCTAssertGreaterThan(atlas?.glyphWidth ?? 0,  0)
            XCTAssertGreaterThan(atlas?.glyphHeight ?? 0, 0)
            XCTAssertNotNil(atlas?.image(forGlyphIndex: 0))
        }
    }

    func testAtlas_imageOutOfBoundsReturnsNil() {
        guard let atlas = GlyphAtlas() else { return XCTFail("atlas init failed") }
        XCTAssertNil(atlas.image(forGlyphIndex: -1))
        XCTAssertNil(atlas.image(forGlyphIndex: 100000))
    }

    func testAtlas_imageInBoundsReturnsImage() {
        guard let atlas = GlyphAtlas() else { return XCTFail("atlas init failed") }
        XCTAssertNotNil(atlas.image(forGlyphIndex: 0))
        XCTAssertNotNil(atlas.image(forGlyphIndex: GlyphAtlas.matrixEncoding.first!))
        XCTAssertNotNil(atlas.image(forGlyphIndex: GlyphAtlas.cols * GlyphAtlas.rows - 1))
    }

    func testAtlas_outOfGamutTargetColorDoesNotCrash() {
        // UIColor / NSColor pickers on wide-gamut displays return colors with
        // components outside [0, 1] (extended sRGB / DisplayP3). The retint
        // path used to trap on `UInt32(negativeCGFloat)`; clamp prevents that.
        let outOfGamut = [
            RGBColor(red: -0.1, green:  0.5, blue:  0.5),
            RGBColor(red:  1.2, green: -0.3, blue:  0.4),
            RGBColor(red:  2.0, green:  2.0, blue:  2.0),
            RGBColor(red: -1.0, green: -1.0, blue: -1.0),
        ]
        for c in outOfGamut {
            XCTAssertNotNil(GlyphAtlas(targetColor: c),
                            "GlyphAtlas init should not crash for out-of-gamut color \(c)")
        }
    }

    // MARK: SYSTEM FAILURE box palette

    func testBoxPalette_hasFiveStops() {
        XCTAssertEqual(GlyphAtlas.boxPalette(target: .matrixGreen).count, 5)
    }

    func testBoxPalette_isMirrorSymmetric() {
        // xmatrix.c walks the inset from -2…+2 around the box; palette must be
        // symmetric so the outer/inner rings look identical.
        let palette = GlyphAtlas.boxPalette(target: .matrixGreen)
        XCTAssertEqual(palette[0], palette[4])
        XCTAssertEqual(palette[1], palette[3])
    }

    func testBoxPalette_darkToMidToBrightLuminance() {
        // dark < mid < bright (approximated by green-channel order since the
        // matrix-green target has zero red/blue and the brightness is encoded
        // in the green component).
        let p = GlyphAtlas.boxPalette(target: .matrixGreen)
        XCTAssertLessThan(p[0].green, p[1].green, "palette[0] should be darker than palette[1]")
        XCTAssertLessThan(p[1].green, p[2].green, "palette[1] should be darker than palette[2]")
    }

    func testBoxPalette_handlesZeroChannel() {
        // Red target: green and blue are 0. boxPalette's `peak` guard prevents
        // a divide-by-zero; here we make sure no NaN/Inf escapes.
        let p = GlyphAtlas.boxPalette(target: ColorPreset.red.color)
        for stop in p {
            XCTAssertFalse(stop.red.isNaN)
            XCTAssertFalse(stop.green.isNaN)
            XCTAssertFalse(stop.blue.isNaN)
            XCTAssertFalse(stop.red.isInfinite)
            XCTAssertFalse(stop.green.isInfinite)
            XCTAssertFalse(stop.blue.isInfinite)
        }
    }
}
