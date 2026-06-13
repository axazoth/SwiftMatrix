//
//  RGBColor.swift
//  MatrixCore
//
//  Platform-neutral sRGB color value used by the rendering pipeline so the
//  core does not need to import AppKit (NSColor) or UIKit (UIColor). Each
//  platform layer converts its native color type to RGBColor before handing
//  it to MatrixRenderer / GlyphAtlas.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import CoreGraphics

/// sRGB color value with unit-range components. The rendering core handles
/// only this type; platform layers bridge to/from NSColor / UIColor at the
/// boundary (`NSColor+RGBColor.swift`, `UIColor+RGBColor.swift`).
public struct RGBColor: Equatable, Sendable, Codable {
    /// sRGB red component in `[0, 1]`.
    public var red: CGFloat
    /// sRGB green component in `[0, 1]`.
    public var green: CGFloat
    /// sRGB blue component in `[0, 1]`.
    public var blue: CGFloat
    /// Alpha in `[0, 1]`. Defaults to `1.0` (fully opaque).
    public var alpha: CGFloat

    /// Constructs an sRGB color. Components are not clamped; callers are
    /// expected to supply values in `[0, 1]`.
    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat = 1.0) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    /// Opaque black — the renderer's default background.
    public static let black = RGBColor(red: 0, green: 0, blue: 0)

    /// The iconic matrix green used by `MatrixRenderer` and `GlyphAtlas` when
    /// no preset is configured. Slightly brighter than `ColorPreset.green` so
    /// that pre-preset code paths still look right.
    public static let matrixGreen = RGBColor(red: 0.00, green: 0.85, blue: 0.00)

    /// CoreGraphics representation in the sRGB color space. Materialized on
    /// each access; cache locally if calling in a tight loop.
    public var cgColor: CGColor {
        CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }

    /// Returns a copy with every component clamped to `[0, 1]`. Apply at
    /// persistence boundaries (UserDefaults / ScreenSaverDefaults decode)
    /// where the data can't be trusted to uphold the unit-range invariant.
    /// NaN components clamp to 0 (the comparison rejects them).
    public func clamped() -> RGBColor {
        func unit(_ v: CGFloat) -> CGFloat { min(1, max(0, v)) }
        return RGBColor(red: unit(red), green: unit(green),
                        blue: unit(blue), alpha: unit(alpha))
    }
}
