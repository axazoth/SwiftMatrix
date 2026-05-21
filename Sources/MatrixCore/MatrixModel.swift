//
//  MatrixModel.swift
//  MatrixCore
//
//  Originally derived from Gaucho Life by Mike Piatek-Jimenez (BSD).
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//  See LICENSE and THIRD_PARTY_NOTICES.md at the repository root.
//

import CoreGraphics
import Foundation

/// The complete state of the matrix rain. Owns a 2D grid of cells and a list
/// of active falling drops. `step()` advances one tick.
public final class MatrixModel {
    /// Current grid width (columns). Zero until `reset(width:height:)` is called.
    public private(set) var gridWidth: Int = 0
    /// Current grid height (rows). Zero until `reset(width:height:)` is called.
    public private(set) var gridHeight: Int = 0
    /// Row-major flat array of cells. Index a cell with `row * gridWidth + col`.
    public private(set) var cells: [Cell] = []
    private var drops: [Drop] = []

    /// Glyph atlas indices the model is currently drawing from. Set this to
    /// switch character sets (Matrix / DNA / hex / etc.). Existing cells fade
    /// out with their old glyphs and new spawns pick from the new set.
    public var encoding: [Int] = GlyphAtlas.matrixEncoding

    /// Multiplied into every cell's brightness each tick. Lower = faster fade
    /// (shorter trails). `var` so the dev app's debug-knob slider can tune
    /// trail length at runtime; not exposed in any user-facing settings UI.
    public var fadeFactor: CGFloat = 0.92
    /// Cells below this brightness are treated as off (skipped by the renderer
    /// and not eligible for glyph churn).
    public let darkThreshold: CGFloat = 0.05
    /// Per-tick probability that an unoccupied column spawns a new drop.
    /// `var` (not `let`) so the macOS dev app's debug-knob slider can tune
    /// rain density at runtime; not exposed in any user-facing settings UI.
    public var spawnProbability: Double = 0.02
    /// Per-tick probability that a lit cell picks a new random glyph (the
    /// flickering rotation effect). `var` for the same dev-app debug-knob
    /// reason as `fadeFactor` and `spawnProbability`.
    public var glyphChurn: Double = 0.04

    public init() {}

    /// Reinitializes the grid to the given dimensions, clearing all cells and
    /// active drops. Non-positive arguments are clamped to `1`.
    public func reset(width: Int, height: Int) {
        gridWidth = max(1, width)
        gridHeight = max(1, height)
        cells = Array(repeating: Cell(), count: gridWidth * gridHeight)
        drops.removeAll(keepingCapacity: true)
    }

    @inline(__always)
    private func index(col: Int, row: Int) -> Int { row * gridWidth + col }

    /// Advances the simulation by one tick: fades all cells, moves each drop,
    /// retires drops that have fully fallen off, and probabilistically spawns
    /// new drops in unoccupied columns.
    public func step() {
        guard gridWidth > 0, gridHeight > 0 else { return }

        for i in 0..<cells.count {
            cells[i].brightness *= fadeFactor
            cells[i].isHead = false
            if cells[i].brightness > darkThreshold && Double.random(in: 0..<1) < glyphChurn {
                cells[i].glyphIndex = randomGlyph()
            }
        }

        var surviving: [Drop] = []
        surviving.reserveCapacity(drops.count)
        for var drop in drops {
            drop.tickCounter += 1
            if drop.tickCounter >= drop.ticksPerCell {
                drop.tickCounter = 0
                drop.headRow += 1
            }
            for offset in 0..<drop.trailLength {
                let row = drop.headRow - offset
                if row < 0 || row >= gridHeight { continue }
                let col = drop.column
                let idx = index(col: col, row: row)
                let isHead = (offset == 0)
                let target: CGFloat = isHead ? 1.0 : max(0.15, 1.0 - CGFloat(offset) / CGFloat(drop.trailLength))
                if target > cells[idx].brightness {
                    cells[idx].brightness = target
                    cells[idx].glyphIndex = randomGlyph()
                }
                if isHead { cells[idx].isHead = true }
            }
            if drop.headRow - drop.trailLength < gridHeight {
                surviving.append(drop)
            }
        }
        drops = surviving

        var occupied = Set<Int>()
        for d in drops { occupied.insert(d.column) }
        for col in 0..<gridWidth where !occupied.contains(col) {
            if Double.random(in: 0..<1) < spawnProbability {
                drops.append(Drop(
                    column: col,
                    headRow: -1,
                    ticksPerCell: Int.random(in: 1...3),
                    trailLength: Int.random(in: 6...18)
                ))
            }
        }
    }

    /// Returns a glyph index sampled uniformly from `encoding`. Falls back to
    /// `16` (atlas index for the digit `0`) if the encoding is somehow empty.
    public func randomGlyph() -> Int {
        encoding.randomElement() ?? 16
    }
}
