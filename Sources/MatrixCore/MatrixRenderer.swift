//
//  MatrixRenderer.swift
//  MatrixCore
//
//  Wraps a MatrixModel + GlyphAtlas + tick timer, and renders into a CGContext.
//  Shared by every platform renderer (NSView on macOS, UIView on iOS/tvOS,
//  ScreenSaverView in the .saver bundle).
//
//  Originally derived from Gaucho Life by Mike Piatek-Jimenez.
//  Copyright © 2020 Gaucho Software, LLC. (BSD 3-Clause)
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//
//  Redistribution and use in source and binary forms, with or without modification,
//  are permitted provided that the following conditions are met:
//
//  1. Redistributions of source code must retain the above copyright notice, this
//     list of conditions and the following disclaimer.
//
//  2. Redistributions in binary form must reproduce the above copyright notice, this
//     list of conditions and the following disclaimer in the documentation and/or
//     other materials provided with the distribution.
//
//  3. Neither the name of the copyright holder nor the names of its contributors
//     may be used to endorse or promote products derived from this software without
//     specific prior written permission.
//
//  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
//  ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
//  WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED.
//  IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT,
//  INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING,
//  BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
//  DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF
//  LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE
//  OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED
//  OF THE POSSIBILITY OF SUCH DAMAGE.
//

import CoreGraphics
import Foundation

/// Wraps a `MatrixModel` + `GlyphAtlas` and renders into a `CGContext`. The
/// renderer is platform-neutral; each platform layer (NSView, UIView,
/// ScreenSaverView) hosts an instance and feeds it a context + bounds.
public final class MatrixRenderer {
    private let model = MatrixModel()
    private let atlas: GlyphAtlas?
    private var timer: Timer?
    private var lastSize: CGSize = .zero

    /// Color drawn behind every frame before glyphs.
    public var background: RGBColor = .black
    /// Target ticks-per-second when using `startTicking(onTick:)`. Platform
    /// hosts using CADisplayLink can call `tickOnce()` at their own cadence.
    public var fps: Double = 18.0
    /// Passthrough to `MatrixModel.spawnProbability`. Exposed so the macOS
    /// dev app's debug-knob slider can tune rain density without needing
    /// access to the otherwise-private model. Not surfaced in any
    /// user-facing settings UI; remove with `MatrixModel.spawnProbability`
    /// if/when the debug-tuning experiment ends.
    public var spawnProbability: Double {
        get { model.spawnProbability }
        set { model.spawnProbability = newValue }
    }
    /// Passthrough to `MatrixModel.fadeFactor`. Same dev-knob purpose as
    /// `spawnProbability`. Higher = longer trails (each tick fades less).
    public var fadeFactor: CGFloat {
        get { model.fadeFactor }
        set { model.fadeFactor = newValue }
    }
    /// Passthrough to `MatrixModel.glyphChurn`. Same dev-knob purpose as
    /// `spawnProbability`. Higher = more flickering glyph rotation in the
    /// trail.
    public var glyphChurn: Double {
        get { model.glyphChurn }
        set { model.glyphChurn = newValue }
    }

    // MARK: SYSTEM FAILURE box state

    /// Enables the periodic xmatrix "SYSTEM FAILURE" overlay.
    public var failureBoxEnabled: Bool = false
    /// Ticks between successive showings of the box (when hidden).
    public var boxIntervalTicks: Int = 400
    /// Ticks the box remains visible before hiding again.
    public var boxVisibleTicks: Int = 72
    private var boxTickCounter: Int = 0
    private var boxVisible: Bool = false
    private let boxPalette: [RGBColor]
    private let boxTextIndices: [Int] = GlyphAtlas.atlasIndices(forString: "SYSTEM FAILURE")

    /// Constructs a renderer with the given tint color and glyph encoding.
    /// The atlas may fail to load; rendering becomes a no-op in that case.
    public init(targetColor: RGBColor = .matrixGreen,
                encoding: [Int] = GlyphAtlas.matrixEncoding) {
        self.atlas = GlyphAtlas(targetColor: targetColor)
        self.boxPalette = GlyphAtlas.boxPalette(target: targetColor)
        self.model.encoding = encoding
    }

    /// Resize the grid if the bounds changed. Idempotent for repeated calls.
    public func ensureSized(for bounds: CGRect) {
        guard let atlas else { return }
        if bounds.size == lastSize && model.gridWidth > 0 { return }
        lastSize = bounds.size
        let cols = max(1, Int(bounds.width)  / atlas.glyphWidth)
        let rows = max(1, Int(bounds.height) / atlas.glyphHeight)
        model.reset(width: cols, height: rows)
    }

    /// Foundation Timer-driven tick loop. Convenient for the macOS dev app.
    /// iOS/tvOS prefer CADisplayLink and should call `tickOnce()` themselves;
    /// the macOS .saver gets ticks from `ScreenSaverView.animateOneFrame`.
    public func startTicking(onTick: @escaping () -> Void) {
        timer?.invalidate()
        let t = Timer.scheduledTimer(withTimeInterval: 1.0 / fps, repeats: true) { [weak self] _ in
            self?.tickOnce()
            onTick()
        }
        // A zero-tolerance repeating timer defeats kernel timer coalescing;
        // Apple's energy guidance recommends ≥10%. A fifth of a frame is
        // imperceptible for rain and lets wakeups batch with other work.
        t.tolerance = (1.0 / fps) * 0.2
        timer = t
    }

    /// Stops the timer started by `startTicking(onTick:)`. Idempotent.
    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// Backstop: the run loop retains a scheduled Timer, so a renderer
    /// released without `stop()` would otherwise leave an orphaned repeating
    /// timer firing forever. Every host currently calls `stop()` first; this
    /// guards the public API against a forgotten call.
    deinit {
        timer?.invalidate()
    }

    /// Advances the model one tick and updates the SYSTEM FAILURE box state.
    /// Safe to call before `ensureSized(for:)` (it just does nothing useful).
    public func tickOnce() {
        model.step()
        if failureBoxEnabled {
            boxTickCounter += 1
            if boxVisible {
                if boxTickCounter >= boxVisibleTicks {
                    boxVisible = false
                    boxTickCounter = 0
                }
            } else if boxTickCounter >= boxIntervalTicks {
                boxVisible = true
                boxTickCounter = 0
            }
        }
    }

    /// Renders the current model state into `ctx`. The context's coordinate
    /// system is assumed to be CoreGraphics-default (y=0 at bottom). UIKit
    /// callers that draw into a flipped CGContext should be careful — the
    /// platform layer is responsible for getting an unflipped context.
    public func render(in ctx: CGContext, bounds: CGRect) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.setFillColor(background.cgColor)
        ctx.fill(bounds)

        guard let atlas else { return }
        let gw = CGFloat(atlas.glyphWidth)
        let gh = CGFloat(atlas.glyphHeight)
        let cols = model.gridWidth
        let rows = model.gridHeight

        for row in 0..<rows {
            for col in 0..<cols {
                let cell = model.cells[row * cols + col]
                if cell.brightness <= model.darkThreshold { continue }
                guard let glyph = atlas.image(forGlyphIndex: cell.glyphIndex) else { continue }
                let x = CGFloat(col) * gw
                let y = bounds.height - CGFloat(row + 1) * gh
                let rect = CGRect(x: x, y: y, width: gw, height: gh)
                ctx.setAlpha(cell.brightness)
                ctx.draw(glyph, in: rect)
            }
        }
        ctx.setAlpha(1.0)

        if boxVisible {
            renderFailureBox(in: ctx, bounds: bounds, atlas: atlas, gw: gw, gh: gh)
        }
    }

    private func renderFailureBox(in ctx: CGContext, bounds: CGRect,
                                  atlas: GlyphAtlas, gw: CGFloat, gh: CGFloat) {
        let textLen = boxTextIndices.count
        let boxW = CGFloat(textLen + 1) * gw
        let boxH = gh * 1.6
        let boxX = (bounds.width  - boxW) / 2
        let boxY = (bounds.height - boxH) / 2

        ctx.setFillColor(background.cgColor)
        ctx.fill(CGRect(x: boxX, y: boxY, width: boxW, height: boxH))

        ctx.setLineWidth(1)
        for i in -2...2 {
            let inset = CGFloat(-i)
            let rect = CGRect(x: boxX - inset, y: boxY - inset,
                              width: boxW + 2 * inset, height: boxH + 2 * inset)
            ctx.setStrokeColor(boxPalette[i + 2].cgColor)
            ctx.stroke(rect)
        }

        let textOriginX = boxX + (boxW - CGFloat(textLen) * gw) / 2
        let textOriginY = boxY + (boxH - gh) / 2
        ctx.setAlpha(1.0)
        for (i, idx) in boxTextIndices.enumerated() {
            guard idx != 0, let glyph = atlas.image(forGlyphIndex: idx) else { continue }
            let rect = CGRect(x: textOriginX + CGFloat(i) * gw,
                              y: textOriginY,
                              width: gw, height: gh)
            ctx.draw(glyph, in: rect)
        }
    }
}
