//
//  MatrixSaverView.swift
//  SwiftMatrix (macOS .saver bundle)
//
//  ScreenSaverView subclass. Hosted by macOS's legacyScreenSaver.appex.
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

import Foundation
import ScreenSaver
import MatrixCore

/// `@objc(MatrixSaverView)` makes the class discoverable by NSPrincipalClass
/// under its bare name (otherwise Swift's module-mangled name would be needed).
@objc(MatrixSaverView)
class MatrixSaverView: ScreenSaverView {
    private var renderer: MatrixRenderer
    private var sheetController: MatrixSettingsWindowController?

    override init?(frame: NSRect, isPreview: Bool) {
        self.renderer = MatrixSaverView.makeRenderer(from: SaverSettings.load())
        super.init(frame: frame, isPreview: isPreview)
        animationTimeInterval = 1.0 / renderer.fps
    }

    required init?(coder: NSCoder) {
        self.renderer = MatrixSaverView.makeRenderer(from: SaverSettings.load())
        super.init(coder: coder)
        animationTimeInterval = 1.0 / renderer.fps
    }

    /// Builds the renderer from persisted settings plus the renderer-tuning
    /// knobs (Spawn Density / Fade Factor / FPS, etc.) the user can set in the
    /// configure sheet. The saver applies them at launch the same way the dev
    /// app does.
    private static func makeRenderer(from settings: MatrixSettingsModel) -> MatrixRenderer {
        let r = MatrixRenderer(targetColor: syncedLaunchColor(settings),
                               encoding: settings.mode.encoding)
        r.failureBoxEnabled = settings.showFailureBox
        let dbg = DevDebugSettings.load()
        r.spawnProbability  = dbg.spawnProbability
        r.fadeFactor        = dbg.fadeFactor
        r.glyphChurn        = dbg.glyphChurn
        r.fps               = dbg.fps
        r.boxIntervalTicks  = dbg.boxIntervalTicks
        r.boxVisibleTicks   = dbg.boxVisibleTicks
        return r
    }

    /// Window of time (seconds) within which sibling saver instances on other
    /// displays are treated as part of the same activation and reuse the first
    /// instance's rolled color. The per-display views are created near-
    /// simultaneously when the saver starts, so a few seconds is ample; after
    /// it lapses a fresh activation rolls a new color.
    private static let randomSyncWindow: TimeInterval = 8

    /// The launch color, coordinated across displays. With random + sync on,
    /// the first display to start rolls a color and records it (with a
    /// timestamp) in the shared saver defaults; other displays starting within
    /// `randomSyncWindow` reuse it, so every screen matches. Nothing is
    /// persisted across activations — a later start rolls fresh. Falls back to
    /// the plain per-instance `launchColor()` when sync (or random) is off.
    private static func syncedLaunchColor(_ settings: MatrixSettingsModel) -> MatrixCore.RGBColor {
        guard settings.randomColor, settings.syncRandomAcrossDisplays else {
            return settings.launchColor()
        }
        let defaults = SaverSettings.defaults
        let now = Date().timeIntervalSince1970
        let colorKey = "randomSyncColor"
        let timeKey = "randomSyncColorAt"
        // abs(): a future-dated stored timestamp (clock change, hand-edited
        // defaults) would otherwise satisfy `now - t < window` forever and
        // pin the "random" color indefinitely.
        if abs(now - defaults.double(forKey: timeKey)) < randomSyncWindow,
           let data = defaults.data(forKey: colorKey),
           let color = try? JSONDecoder().decode(MatrixCore.RGBColor.self, from: data) {
            return color.clamped()   // another display already rolled for this activation
        }
        let color = settings.launchColor()
        if let data = try? JSONEncoder().encode(color) {
            defaults.set(data, forKey: colorKey)
            defaults.set(now, forKey: timeKey)
            defaults.synchronize()
        }
        return color
    }

    override func draw(_ rect: NSRect) {
        super.draw(rect)
        renderer.ensureSized(for: bounds)
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        renderer.render(in: ctx, bounds: bounds)
    }

    override func startAnimation() {
        super.startAnimation()
        guard !isPreview else { return }
        // Re-roll the color for THIS activation (NO heartbeat). syncedLaunchColor
        // rolls fresh when the shared timestamp is stale (> randomSyncWindow) and
        // reuses within it, so sibling displays at the same activation still match.
        renderer = MatrixSaverView.makeRenderer(from: SaverSettings.load())
        animationTimeInterval = 1.0 / renderer.fps
        renderer.ensureSized(for: bounds)
        setNeedsDisplay(bounds)
    }

    /// ScreenSaverView's own animation tick — fires every animationTimeInterval.
    override func animateOneFrame() {
        renderer.tickOnce()
        setNeedsDisplay(bounds)
    }

    override var hasConfigureSheet: Bool { true }

    override var configureSheet: NSWindow? {
        // Recreate per show so the sheet always reflects current persisted
        // state (the saver host can re-enter the configure flow at any time).
        sheetController = MatrixSettingsWindowController(
            settings: SaverSettings.load(),
            onCommit: { SaverSettings.save($0) },
            showDebugKnobs: true)
        return sheetController?.window
    }
}
