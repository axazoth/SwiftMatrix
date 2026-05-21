//
//  UIColor+RGBColor.swift
//  SwiftMatrix (UIKit shared — iOS + tvOS)
//
//  Bridges between UIKit's UIColor and MatrixCore's platform-neutral
//  RGBColor.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import UIKit
import MatrixCore

extension RGBColor {
    /// Converts a `UIColor` into the platform-neutral `RGBColor`. UIKit returns
    /// components from the color's native color space — for most app-supplied
    /// colors that's sRGB.
    public init(_ color: UIColor) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        self.init(red: r, green: g, blue: b, alpha: a)
    }

    /// Reverse bridge: materialize a `UIColor` from these components.
    public var uiColor: UIColor {
        UIColor(red: red, green: green, blue: blue, alpha: alpha)
    }
}
