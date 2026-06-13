//
//  MatrixUIView.swift
//  SwiftMatrix (UIKit shared — iOS + tvOS)
//
//  UIView that renders the MatrixCore pipeline. Drives ticks via CADisplayLink
//  for display-synced smoothness.
//
//  Note on coordinate systems: UIKit pre-flips the draw context so y increases
//  downward; MatrixRenderer was written for CG-default y-up (NSView). We undo
//  the UIKit flip with a CTM transform before handing the context to the
//  renderer. The renderer then draws glyph CGImages in y-up, which matches
//  the source PNG's orientation.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import UIKit
import MatrixCore

/// UIView that renders the MatrixCore pipeline. Drives ticks via
/// `CADisplayLink` so the rain is display-synced. Use from both iOS and
/// tvOS app targets.
public final class MatrixUIView: UIView {
    private var renderer: MatrixRenderer
    private var displayLink: CADisplayLink?
    /// Timestamp of the last model advance. The display link is allowed to
    /// fire faster than the simulation rate (displays quantize the frame-
    /// rate range), so `tick()` gates model steps to 18 Hz — matching the
    /// macOS/saver cadence instead of running ~33% fast (and hot) at 24 Hz.
    private var lastModelTick: CFTimeInterval = 0
    private static let modelTickInterval: CFTimeInterval = 1.0 / 18.0

    /// Designated initializer used by the iOS/tvOS root view controllers.
    /// The view sets its own black background and `isOpaque = true` so the
    /// system doesn't composite over a transparent backing store.
    public init(targetColor: RGBColor = .matrixGreen,
                encoding: [Int] = GlyphAtlas.matrixEncoding,
                failureBoxEnabled: Bool = false) {
        let r = MatrixRenderer(targetColor: targetColor, encoding: encoding)
        r.failureBoxEnabled = failureBoxEnabled
        self.renderer = r
        super.init(frame: .zero)
        backgroundColor = .black
        isOpaque = true
        contentMode = .redraw
    }

    public required init?(coder: NSCoder) {
        let r = MatrixRenderer()
        self.renderer = r
        super.init(coder: coder)
        backgroundColor = .black
        isOpaque = true
        contentMode = .redraw
    }

    /// Replace the renderer (e.g. after the user changes color or mode).
    public func replaceRenderer(targetColor: RGBColor, encoding: [Int], failureBoxEnabled: Bool) {
        let r = MatrixRenderer(targetColor: targetColor, encoding: encoding)
        r.failureBoxEnabled = failureBoxEnabled
        renderer = r
        setNeedsDisplay()
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { startDisplayLink() } else { stopDisplayLink() }
    }

    private func startDisplayLink() {
        stopDisplayLink()
        lastModelTick = 0
        let link = CADisplayLink(target: self, selector: #selector(tick))
        // Cap to ~30fps — our MatrixModel ticks at 18fps and a higher rate
        // would just redraw identical frames and waste battery.
        if #available(iOS 15.0, tvOS 15.0, *) {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 18, maximum: 30, preferred: 24)
        } else {
            link.preferredFramesPerSecond = 24
        }
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stopDisplayLink() {
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        // Advance the simulation only when a full 18 Hz interval has
        // elapsed (with 5% slack so display-link jitter doesn't skip
        // intervals); callbacks in between would redraw an identical frame
        // and waste battery.
        guard link.timestamp - lastModelTick >= MatrixUIView.modelTickInterval * 0.95 else { return }
        lastModelTick = link.timestamp
        renderer.tickOnce()
        setNeedsDisplay()
    }

    public override func draw(_ rect: CGRect) {
        renderer.ensureSized(for: bounds)
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }
        // Convert from UIKit's y-down flipped context to CG-default y-up so
        // the renderer's geometry math (and CGImage drawing) lines up.
        ctx.translateBy(x: 0, y: bounds.height)
        ctx.scaleBy(x: 1, y: -1)
        renderer.render(in: ctx, bounds: bounds)
    }
}
