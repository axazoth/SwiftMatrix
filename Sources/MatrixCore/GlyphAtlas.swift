//
//  GlyphAtlas.swift
//  MatrixCore
//
//  Originally derived from Gaucho Life by Mike Piatek-Jimenez (BSD).
//  Glyph atlas + recoloring logic adapted from xscreensaver's xmatrix.c
//  (Jamie Zawinski et al., MIT-style license).
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//  See LICENSE and THIRD_PARTY_NOTICES.md at the repository root.
//

import CoreGraphics
import Foundation
import ImageIO

/// Loads `matrix1.png` (a 16-col × 13-row grid of katakana/digit glyphs) and
/// caches per-glyph CGImages re-tinted to a target color.
public final class GlyphAtlas {
    /// Atlas grid width — the source PNG is laid out as `cols` × `rows` cells.
    public static let cols = 16
    /// Atlas grid height.
    public static let rows = 13

    /// Default xmatrix encoding: digits 0-9 + 16 katakana glyphs.
    public static let matrixEncoding: [Int] = [
        16, 17, 18, 19, 20, 21, 22, 23, 24, 25,
        192, 193, 194, 195, 196, 197, 198, 199,
        200, 201, 202, 203, 204, 205, 206, 207
    ]
    /// Decimal digits 0-9 (atlas indices 16-25).
    public static let decimalEncoding: [Int] = Array(16...25)
    /// Binary digits 0 and 1.
    public static let binaryEncoding: [Int] = [16, 17]
    /// Hex: digits 0-9 plus A-F.
    public static let hexEncoding: [Int] = Array(16...25) + [33, 34, 35, 36, 37, 38]
    /// DNA bases: A, C, G, T (atlas indices 33, 35, 39, 52).
    public static let dnaEncoding: [Int] = [33, 35, 39, 52]
    /// Digits 0-9 plus all uppercase A-Z.
    public static let asciiEncoding: [Int] = Array(16...25) + Array(33...58)

    /// Width in pixels of a single atlas cell.
    public let glyphWidth: Int
    /// Height in pixels of a single atlas cell.
    public let glyphHeight: Int
    private let glyphs: [CGImage]

    /// Loads `matrix1.png` from the bundled MatrixCore resources, re-tints it
    /// to `targetColor` using the xmatrix recolor algorithm, and slices it
    /// into per-glyph CGImages. Returns `nil` if the PNG is missing or the
    /// CGContext can't be allocated.
    public init?(targetColor: RGBColor = .matrixGreen) {
        guard let url = Bundle.module.url(forResource: "matrix1", withExtension: "png"),
              let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let atlas = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            return nil
        }
        let atlasW = atlas.width
        let atlasH = atlas.height
        self.glyphWidth  = atlasW / GlyphAtlas.cols
        self.glyphHeight = atlasH / GlyphAtlas.rows

        guard let recolored = GlyphAtlas.retint(atlas, to: targetColor) else { return nil }

        var slices: [CGImage] = []
        slices.reserveCapacity(GlyphAtlas.cols * GlyphAtlas.rows)
        for r in 0..<GlyphAtlas.rows {
            for c in 0..<GlyphAtlas.cols {
                let rect = CGRect(x: c * glyphWidth, y: r * glyphHeight,
                                  width: glyphWidth, height: glyphHeight)
                if let slice = recolored.cropping(to: rect) {
                    slices.append(slice)
                } else {
                    return nil
                }
            }
        }
        self.glyphs = slices
    }

    /// Returns the tinted CGImage at `idx`, or `nil` if `idx` is out of bounds.
    /// Bounds are `[0, cols * rows)`.
    public func image(forGlyphIndex idx: Int) -> CGImage? {
        guard idx >= 0 && idx < glyphs.count else { return nil }
        return glyphs[idx]
    }

    /// Slices the source `matrix1.png` atlas to a single glyph cell and
    /// returns it as a CGImage. Internal helper shared by the soft and
    /// crisp template-glyph functions below.
    private static func loadAtlasGlyph(at idx: Int) -> (CGImage, Int, Int)? {
        guard let url = Bundle.module.url(forResource: "matrix1", withExtension: "png"),
              let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let atlas = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        let glyphW = atlas.width / cols
        let glyphH = atlas.height / rows
        guard idx >= 0 && idx < cols * rows else { return nil }
        let r = idx / cols
        let c = idx % cols
        let rect = CGRect(x: c * glyphW, y: r * glyphH, width: glyphW, height: glyphH)
        guard let cropped = atlas.cropping(to: rect) else { return nil }
        return (cropped, glyphW, glyphH)
    }

    /// Returns a single atlas glyph as an alpha-only CGImage suitable for
    /// a system NSImage / UIImage marked `isTemplate = true` (e.g. a macOS
    /// menu-bar status item icon). The source PNG's green-channel intensity
    /// is mapped to alpha so the system can tint the result to whatever
    /// color the menu bar wants. RGB channels are zeroed; the caller is
    /// expected to apply the template flag at the platform-image layer.
    ///
    /// Preserves the source PNG's anti-aliasing — the resulting glyph has
    /// a soft halo of partially-transparent pixels. Use
    /// `crispTemplateGlyph(forIndex:upscale:alphaThreshold:)` instead when
    /// the icon will be displayed at a small size and the soft edges look
    /// fuzzy (e.g. a macOS menu-bar status item).
    public static func templateGlyph(forIndex idx: Int) -> CGImage? {
        guard let (cropped, glyphW, glyphH) = loadAtlasGlyph(at: idx) else { return nil }

        let cs = CGColorSpaceCreateDeviceRGB()
        let bpr = glyphW * 4
        guard let ctx = CGContext(data: nil, width: glyphW, height: glyphH,
                                  bitsPerComponent: 8, bytesPerRow: bpr,
                                  space: cs,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            return nil
        }
        ctx.draw(cropped, in: CGRect(x: 0, y: 0, width: glyphW, height: glyphH))
        guard let bytes = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return nil }

        // Source glyph is green-on-black; the green channel intensity is the
        // glyph's opacity. Zero RGB so the template-image tinting at the
        // system level governs the final color.
        let count = glyphW * glyphH
        for i in 0..<count {
            let p = i * 4
            let alpha = bytes[p + 1]   // G channel
            bytes[p]     = 0
            bytes[p + 1] = 0
            bytes[p + 2] = 0
            bytes[p + 3] = alpha
        }
        return ctx.makeImage()
    }

    /// Same template-glyph idea as `templateGlyph(forIndex:)` but:
    ///   1. **Thresholded alpha** — each source pixel is either fully opaque
    ///      or fully transparent based on `alphaThreshold` (compared against
    ///      the source green-channel intensity). Removes the soft halo /
    ///      glow that the atlas PNG bakes in.
    ///   2. **Integer nearest-neighbor upscale** — each source pixel becomes
    ///      an `upscale × upscale` block in the output. Pixel count scales
    ///      up linearly while edges stay perfectly sharp (no interpolation).
    ///
    /// Intended for small UI surfaces where the soft-edged version reads
    /// as "fuzzy" — most notably the macOS menu-bar status item.
    /// `upscale: 4` is a reasonable default (gives a Retina-friendly pixel
    /// budget without ballooning memory); `alphaThreshold: 96` keeps most
    /// of the glyph body while dropping the lightest halo pixels.
    public static func crispTemplateGlyph(forIndex idx: Int,
                                          upscale: Int = 4,
                                          alphaThreshold: UInt8 = 96) -> CGImage? {
        guard let (cropped, glyphW, glyphH) = loadAtlasGlyph(at: idx) else { return nil }

        // First pass: render the source cell into a tight RGBA buffer.
        let cs = CGColorSpaceCreateDeviceRGB()
        let srcBpr = glyphW * 4
        guard let srcCtx = CGContext(data: nil, width: glyphW, height: glyphH,
                                     bitsPerComponent: 8, bytesPerRow: srcBpr,
                                     space: cs,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            return nil
        }
        srcCtx.draw(cropped, in: CGRect(x: 0, y: 0, width: glyphW, height: glyphH))
        guard let srcBytes = srcCtx.data?.assumingMemoryBound(to: UInt8.self) else { return nil }

        // Second pass: walk source pixels and stamp upscale × upscale blocks
        // into the destination. Threshold green-channel intensity to decide
        // whether the block is opaque-black or fully transparent.
        let scale = max(1, upscale)
        let outW = glyphW * scale
        let outH = glyphH * scale
        let outBpr = outW * 4
        guard let outCtx = CGContext(data: nil, width: outW, height: outH,
                                     bitsPerComponent: 8, bytesPerRow: outBpr,
                                     space: cs,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            return nil
        }
        guard let outBytes = outCtx.data?.assumingMemoryBound(to: UInt8.self) else { return nil }

        for sy in 0..<glyphH {
            for sx in 0..<glyphW {
                let intensity = srcBytes[sy * srcBpr + sx * 4 + 1]   // G
                let alpha: UInt8 = intensity >= alphaThreshold ? 255 : 0
                if alpha == 0 { continue }   // dst is already zero-initialized
                for by in 0..<scale {
                    let oy = sy * scale + by
                    for bx in 0..<scale {
                        let ox = sx * scale + bx
                        let p = oy * outBpr + ox * 4
                        // RGB stays 0 (template); alpha drives visibility.
                        outBytes[p + 3] = alpha
                    }
                }
            }
        }
        return outCtx.makeImage()
    }

    /// Maps a printable ASCII character to its atlas index.
    /// Same mapping as xmatrix.c's char_map[]: printable ASCII 32-127 lives
    /// at atlas indices 0-95, so the offset is `ascii - 32`. Returns 0 for
    /// anything out of range (which is the space-ish first cell).
    public static func atlasIndex(forASCII char: Character) -> Int {
        guard let scalar = char.asciiValue, scalar >= 32, scalar < 128 else { return 0 }
        return Int(scalar) - 32
    }

    /// Convenience over `atlasIndex(forASCII:)`: maps each character of `s` to
    /// its atlas index. Returns an empty array for an empty string.
    public static func atlasIndices(forString s: String) -> [Int] {
        s.map { atlasIndex(forASCII: $0) }
    }

    /// Computes the 5-stop palette (dark, mid, bright, mid, dark) used by
    /// xmatrix.c's SYSTEM FAILURE box, derived from the target color so the
    /// box border matches the chosen rain color.
    public static func boxPalette(target: RGBColor) -> [RGBColor] {
        let tr = target.red
        let tg = target.green
        let tb = target.blue
        let peakRaw = max(max(tr, tg), tb)
        let peak = peakRaw > 0 ? peakRaw : 1.0
        let scale = (210.0 / 255.0) / peak
        let nr = tr * scale, ng = tg * scale, nb = tb * scale

        func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
        let dark   = RGBColor(red: tr * 0.12, green: tg * 0.12, blue: tb * 0.12)
        let mid    = RGBColor(red: lerp(nr, 1, 0.30),
                              green: lerp(ng, 1, 0.30),
                              blue:  lerp(nb, 1, 0.30))
        let bright = RGBColor(red: lerp(nr, 1, 0.85),
                              green: lerp(ng, 1, 0.85),
                              blue:  lerp(nb, 1, 0.85))
        return [dark, mid, bright, mid, dark]
    }

    // MARK: - Recoloring

    /// Re-tints a green-on-black atlas to `target`, preserving white-cored glow
    /// highlights. Same algorithm as xmatrix.c's m_recolor_pixmap: split each
    /// pixel into white (min(R,B)) and color (G - min(R,B)) components, rebuild
    /// with the colored component scaled by the target RGB.
    private static func retint(_ atlas: CGImage, to target: RGBColor) -> CGImage? {
        let w = atlas.width
        let h = atlas.height
        let cs = CGColorSpaceCreateDeviceRGB()
        let bpr = w * 4
        guard let ctx = CGContext(data: nil, width: w, height: h,
                                  bitsPerComponent: 8, bytesPerRow: bpr,
                                  space: cs,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            return nil
        }
        ctx.draw(atlas, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let bytes = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return nil }

        // Clamp to [0, 1] before casting to UInt32 — UIKit/AppKit color pickers
        // on wide-gamut displays return extended-sRGB UIColor/NSColor with
        // out-of-gamut components (often negative for deep saturated colors),
        // and `UInt32(negativeCGFloat)` traps. Clipping here means the rendered
        // tint may not exactly match the picker swatch, but the alternative is
        // a crash the moment the user picks certain vivid colors.
        @inline(__always) func channelToByte(_ c: CGFloat) -> UInt32 {
            UInt32(max(0, min(1, c)) * 255)
        }
        let tr = channelToByte(target.red)
        let tg = channelToByte(target.green)
        let tb = channelToByte(target.blue)

        let count = w * h
        for i in 0..<count {
            let p = i * 4
            let r = UInt32(bytes[p])
            let g = UInt32(bytes[p + 1])
            let b = UInt32(bytes[p + 2])
            let white = min(r, b)
            let color = g > white ? g - white : 0
            bytes[p]     = UInt8(min(255, white + (color * tr) / 255))
            bytes[p + 1] = UInt8(min(255, white + (color * tg) / 255))
            bytes[p + 2] = UInt8(min(255, white + (color * tb) / 255))
        }
        return ctx.makeImage()
    }
}
