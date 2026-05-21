//
//  MatrixRendererTests.swift
//  MatrixCoreTests
//
//  Renderer state machine: init defaults, tickOnce safety, failure-box
//  visibility cycle, and render-into-CGContext smoke. These tests exercise
//  the renderer without a window — they draw into an in-memory CGContext.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import XCTest
import CoreGraphics
@testable import MatrixCore

final class MatrixRendererTests: XCTestCase {

    // MARK: Init

    func testInit_defaults() {
        let r = MatrixRenderer()
        XCTAssertFalse(r.failureBoxEnabled)
        XCTAssertEqual(r.background, .black)
        XCTAssertGreaterThan(r.fps, 0)
    }

    func testInit_acceptsCustomColorAndEncoding() {
        let r = MatrixRenderer(targetColor: ColorPreset.amber.color,
                               encoding: GlyphAtlas.hexEncoding)
        XCTAssertFalse(r.failureBoxEnabled)
    }

    // MARK: tickOnce safety

    func testTickOnce_doesNotCrashBeforeEnsureSized() {
        let r = MatrixRenderer()
        // No bounds set yet — the underlying model has a 0×0 grid.
        r.tickOnce()
        r.tickOnce()
    }

    func testTickOnce_repeats() {
        let r = MatrixRenderer()
        r.ensureSized(for: CGRect(x: 0, y: 0, width: 100, height: 60))
        for _ in 0..<50 { r.tickOnce() }
    }

    // MARK: ensureSized

    func testEnsureSized_idempotentForSameBounds() {
        let r = MatrixRenderer()
        let bounds = CGRect(x: 0, y: 0, width: 100, height: 60)
        r.ensureSized(for: bounds)
        r.ensureSized(for: bounds)
        r.ensureSized(for: bounds)
        // No crash, no assert — idempotency is a behavioral promise.
    }

    func testEnsureSized_resizesWhenBoundsChange() {
        // Behaviorally: a 100×60 then a 200×60 should accept the new width
        // without leaving stale state. We can't peek at the internal model,
        // but we can verify the renderer still ticks and renders cleanly.
        let r = MatrixRenderer()
        r.ensureSized(for: CGRect(x: 0, y: 0, width: 100, height: 60))
        r.tickOnce()
        r.ensureSized(for: CGRect(x: 0, y: 0, width: 200, height: 60))
        r.tickOnce()
        let ctx = makeContext(width: 200, height: 60)
        r.render(in: ctx, bounds: CGRect(x: 0, y: 0, width: 200, height: 60))
    }

    // MARK: render

    func testRender_zeroBoundsDoesNotCrash() {
        let r = MatrixRenderer()
        let ctx = makeContext(width: 1, height: 1)
        r.render(in: ctx, bounds: .zero)
    }

    func testRender_validBoundsDoesNotCrash() {
        let r = MatrixRenderer()
        let ctx = makeContext(width: 200, height: 120)
        let bounds = CGRect(x: 0, y: 0, width: 200, height: 120)
        r.ensureSized(for: bounds)
        for _ in 0..<10 { r.tickOnce() }
        r.render(in: ctx, bounds: bounds)
    }

    // MARK: Failure box cycle

    func testFailureBox_disabledByDefault_neverShows() {
        let r = MatrixRenderer()
        r.ensureSized(for: CGRect(x: 0, y: 0, width: 100, height: 60))
        for _ in 0..<5000 { r.tickOnce() }
        // No crash; box never enabled, so internal box state never trips.
        // (Can't observe `boxVisible` directly — private. This is a smoke
        // test that disabled state is stable.)
    }

    func testFailureBox_cycleIsBounded() {
        // Configure short cycle so we can step through visible/hidden phases
        // without burning thousands of ticks. We assert via render: the box
        // visible state should produce a render that completes successfully.
        let r = MatrixRenderer()
        r.boxIntervalTicks = 4
        r.boxVisibleTicks = 2
        r.failureBoxEnabled = true
        let bounds = CGRect(x: 0, y: 0, width: 240, height: 80)
        r.ensureSized(for: bounds)
        let ctx = makeContext(width: 240, height: 80)
        // After boxIntervalTicks the box should be visible. We can't observe
        // it directly; but rendering should still succeed.
        for _ in 0..<20 {
            r.tickOnce()
            r.render(in: ctx, bounds: bounds)
        }
    }

    // MARK: Helpers

    private func makeContext(width: Int, height: Int) -> CGContext {
        let cs = CGColorSpaceCreateDeviceRGB()
        return CGContext(data: nil, width: width, height: height,
                         bitsPerComponent: 8, bytesPerRow: width * 4,
                         space: cs,
                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    }
}
