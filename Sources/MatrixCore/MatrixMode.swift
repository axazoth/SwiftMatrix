//
//  MatrixMode.swift
//  MatrixCore
//
//  Glyph-set selector. Each mode resolves to a list of atlas indices the
//  model picks from when seeding new cells.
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

/// Which glyph set the rain pulls from. Each case resolves to a list of
/// atlas indices in `MatrixModel.encoding`; the model picks uniformly from
/// that list when seeding new cells. Raw values are persisted in UserDefaults.
public enum MatrixMode: String, CaseIterable, Sendable, Codable {
    case matrix, dna, binary, hex, decimal, ascii

    /// Human-readable label shown in settings UI.
    public var displayName: String {
        switch self {
        case .matrix:  return "Matrix (katakana + digits)"
        case .dna:     return "DNA (A C G T)"
        case .binary:  return "Binary (0 1)"
        case .hex:     return "Hexadecimal (0-9 A-F)"
        case .decimal: return "Decimal (0-9)"
        case .ascii:   return "ASCII (digits + A-Z)"
        }
    }

    /// Atlas indices for this mode's glyph set. Use as `MatrixModel.encoding`.
    public var encoding: [Int] {
        switch self {
        case .matrix:  return GlyphAtlas.matrixEncoding
        case .dna:     return GlyphAtlas.dnaEncoding
        case .binary:  return GlyphAtlas.binaryEncoding
        case .hex:     return GlyphAtlas.hexEncoding
        case .decimal: return GlyphAtlas.decimalEncoding
        case .ascii:   return GlyphAtlas.asciiEncoding
        }
    }
}
