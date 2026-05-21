//
//  NSColor+RGBColor.swift
//  SwiftMatrix (macOS shared)
//
//  Bridges between AppKit's NSColor and MatrixCore's platform-neutral
//  RGBColor. Used by both the dev app and the .saver bundle.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import AppKit
import MatrixCore

// `extension MatrixCore.RGBColor` (rather than bare `RGBColor`) avoids an
// ambiguity with Carbon's QuickDraw `RGBColor` struct, which AppKit imports
// transitively on macOS.
extension MatrixCore.RGBColor {
    /// Converts an `NSColor` into the platform-neutral `RGBColor`. Reads the
    /// color through the sRGB color space so the components are well-defined
    /// even if `color` was created in a device or named color space.
    public init(_ color: NSColor) {
        let rgb = color.usingColorSpace(.sRGB) ?? color
        self.init(red: rgb.redComponent,
                  green: rgb.greenComponent,
                  blue: rgb.blueComponent,
                  alpha: rgb.alphaComponent)
    }

    /// Reverse bridge: materialize an sRGB `NSColor`.
    public var nsColor: NSColor {
        NSColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }
}
