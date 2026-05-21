//
//  MatrixColumn.swift
//  MatrixCore
//
//  Originally derived from Gaucho Life by Mike Piatek-Jimenez (BSD).
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//  See LICENSE and THIRD_PARTY_NOTICES.md at the repository root.
//

import CoreGraphics

/// One falling "drop" of glyphs. Each column may have zero or more active
/// drops at once. A drop is a head position that descends and leaves a fading
/// trail behind it.
public struct Drop {
    /// Column index in the grid (0-indexed from the left).
    public var column: Int
    /// Row index of the drop's brightest cell. May be `-1` (just above the
    /// grid) or beyond `gridHeight` (the head has fallen off but the trail
    /// is still on screen).
    public var headRow: Int
    /// How many model ticks elapse before the head advances one row. Higher
    /// values produce slower-falling drops.
    public var ticksPerCell: Int
    /// Ticks accumulated toward the next row advance. Reset when it reaches
    /// `ticksPerCell`.
    public var tickCounter: Int
    /// Number of rows behind the head that fade out as the trail.
    public var trailLength: Int

    public init(column: Int, headRow: Int, ticksPerCell: Int, trailLength: Int, tickCounter: Int = 0) {
        self.column = column
        self.headRow = headRow
        self.ticksPerCell = ticksPerCell
        self.trailLength = trailLength
        self.tickCounter = tickCounter
    }
}

/// One cell in the grid. Brightness decays each tick; glyph rotates occasionally.
public struct Cell {
    /// Brightness in `[0, 1]`. The renderer multiplies the tinted glyph by
    /// this value (`ctx.setAlpha`). Anything `<= MatrixModel.darkThreshold`
    /// is skipped by the renderer.
    public var brightness: CGFloat
    /// Index into the `GlyphAtlas` selecting which character is drawn.
    public var glyphIndex: Int
    /// `true` only on the leading edge of an active drop. The renderer is
    /// free to draw heads at peak brightness or with a different tint.
    public var isHead: Bool

    public init(brightness: CGFloat = 0, glyphIndex: Int = 0, isHead: Bool = false) {
        self.brightness = brightness
        self.glyphIndex = glyphIndex
        self.isHead = isHead
    }
}
