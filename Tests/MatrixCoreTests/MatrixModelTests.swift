//
//  MatrixModelTests.swift
//  MatrixCoreTests
//
//  Drop dynamics and grid invariants: brightness bounds, head-cell
//  semantics, encoding switching, and resilience to tight grids.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import XCTest
import CoreGraphics
@testable import MatrixCore

final class MatrixModelTests: XCTestCase {

    // MARK: Grid reset

    func testReset_establishesGridDimensions() {
        let m = MatrixModel()
        m.reset(width: 10, height: 8)
        XCTAssertEqual(m.gridWidth, 10)
        XCTAssertEqual(m.gridHeight, 8)
        XCTAssertEqual(m.cells.count, 80)
        XCTAssertTrue(m.cells.allSatisfy { $0.brightness == 0 })
    }

    func testReset_clampsNonPositiveToOne() {
        let m = MatrixModel()
        m.reset(width: 0, height: -5)
        XCTAssertEqual(m.gridWidth, 1)
        XCTAssertEqual(m.gridHeight, 1)
        XCTAssertEqual(m.cells.count, 1)
    }

    func testReset_clearsExistingDrops() {
        let m = MatrixModel()
        m.reset(width: 4, height: 4)
        for _ in 0..<500 { m.step() }
        m.reset(width: 4, height: 4)
        XCTAssertTrue(m.cells.allSatisfy { $0.brightness == 0 })
    }

    // MARK: Step

    func testStep_doesNotCrashOnEmptyGrid() {
        let m = MatrixModel()
        m.step()
        XCTAssertEqual(m.cells.count, 0)
    }

    func testStep_eventuallyLightsACell() {
        let m = MatrixModel()
        m.reset(width: 8, height: 8)
        for _ in 0..<500 { m.step() }
        XCTAssertTrue(m.cells.contains(where: { $0.brightness > m.darkThreshold }))
    }

    func testStep_brightnessStaysInUnitRange() {
        let m = MatrixModel()
        m.reset(width: 6, height: 6)
        for _ in 0..<500 {
            m.step()
            for cell in m.cells {
                XCTAssertGreaterThanOrEqual(cell.brightness, 0)
                XCTAssertLessThanOrEqual(cell.brightness, 1.0 + 1e-9)
            }
        }
    }

    func testStep_glyphIndicesStayInCurrentEncoding() {
        let m = MatrixModel()
        m.encoding = GlyphAtlas.binaryEncoding   // only 16 and 17
        m.reset(width: 6, height: 6)
        let allowed = Set(m.encoding)
        // Run plenty of steps then scan all lit cells.
        for _ in 0..<400 { m.step() }
        for cell in m.cells where cell.brightness > m.darkThreshold {
            XCTAssertTrue(allowed.contains(cell.glyphIndex),
                          "Cell glyph \(cell.glyphIndex) is outside the active binary encoding")
        }
    }

    func testStep_atMostOneHeadCellPerColumn() {
        // A drop has exactly one head; multiple drops per column are
        // disallowed by the spawn logic. So per column, at most one head
        // should ever be lit on any given tick.
        let m = MatrixModel()
        m.reset(width: 12, height: 12)
        for _ in 0..<200 {
            m.step()
            for col in 0..<m.gridWidth {
                let heads = (0..<m.gridHeight).reduce(0) { acc, row in
                    acc + (m.cells[row * m.gridWidth + col].isHead ? 1 : 0)
                }
                XCTAssertLessThanOrEqual(heads, 1, "column \(col) has \(heads) head cells")
            }
        }
    }

    func testRandomGlyph_returnsFromEncoding() {
        let m = MatrixModel()
        m.encoding = GlyphAtlas.hexEncoding
        let allowed = Set(m.encoding)
        for _ in 0..<200 {
            XCTAssertTrue(allowed.contains(m.randomGlyph()))
        }
    }

    func testEncodingSwitch_appliesToFutureSpawns() {
        // After switching encoding, every newly-written head cell should pick
        // from the new encoding. Heads on any one tick are racy (a drop may be
        // off-grid that frame), so we sample across many ticks.
        let m = MatrixModel()
        m.reset(width: 20, height: 20)
        for _ in 0..<200 { m.step() }   // saturate before switching
        m.encoding = [25]               // glyph for '9' only
        var observed = 0
        for _ in 0..<2000 {
            m.step()
            for cell in m.cells where cell.isHead {
                XCTAssertEqual(cell.glyphIndex, 25,
                               "head glyph \(cell.glyphIndex) is outside the active encoding")
                observed += 1
            }
        }
        XCTAssertGreaterThan(observed, 0,
                             "no head cells observed across 2000 ticks; spawn logic may be broken")
    }

    // MARK: Constants

    func testModel_constantsAreReasonable() {
        let m = MatrixModel()
        XCTAssertGreaterThan(m.fadeFactor, 0)
        XCTAssertLessThan(m.fadeFactor, 1)
        XCTAssertGreaterThan(m.darkThreshold, 0)
        XCTAssertLessThan(m.darkThreshold, 1)
        XCTAssertGreaterThan(m.spawnProbability, 0)
        XCTAssertLessThan(m.spawnProbability, 1)
        XCTAssertGreaterThan(m.glyphChurn, 0)
        XCTAssertLessThan(m.glyphChurn, 1)
    }
}
