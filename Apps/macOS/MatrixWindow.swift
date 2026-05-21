//
//  MatrixWindow.swift
//  SwiftMatrix (macOS app)
//
//  Custom NSWindow that can optionally bypass the system's
//  `constrainFrameRect(_:to:)` clamp so the user can resize the rain
//  window over the Dock area. Only the "Stays in Background" right-click
//  toggle flips that bit on; normal-mode windows still get clamped to
//  `screen.visibleFrame` so the user can't accidentally drag a Dock-
//  obscured edge they can't grab.
//
//  Originally derived from Gaucho Life by Mike Piatek-Jimenez (BSD 3-Clause).
//  See LICENSE and THIRD_PARTY_NOTICES.md at the repository root.
//

import Cocoa

final class MatrixWindow: NSWindow {

    /// When `true`, `constrainFrameRect(_:to:)` returns the proposed rect
    /// unchanged — letting the user (or programmatic code) extend the
    /// window over the Dock and menu-bar regions. MatrixView toggles this
    /// in sync with `isStaysInBackground`.
    var allowsFullScreenFrame: Bool = false

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        if allowsFullScreenFrame { return frameRect }
        return super.constrainFrameRect(frameRect, to: screen)
    }
}
