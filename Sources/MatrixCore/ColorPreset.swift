//
//  ColorPreset.swift
//  MatrixCore
//
//  Built-in color choices for the rain. Values mirror xmatrix.c's
//  m_resolve_target_color (16-bit values rescaled to [0,1]); the enum
//  scaffolding was extracted from Gaucho Life's MatrixSettings.swift.
//
//  Originally derived from Gaucho Life by Mike Piatek-Jimenez.
//  Copyright © 2020 Gaucho Software, LLC. (BSD 3-Clause)
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//
//  Color values are additionally derived from xscreensaver's xmatrix.c
//  by Jamie Zawinski (MIT-style license — see THIRD_PARTY_NOTICES.md).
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

/// Built-in color choices the user can pick from in each app's settings UI.
/// The raw values are persisted in UserDefaults; the case order is the order
/// shown in settings tables.
public enum ColorPreset: String, CaseIterable, Sendable, Codable {
    case green, amber, orange, cyan, red, white, purple, blue

    /// Human-readable label shown in settings UI.
    public var displayName: String {
        switch self {
        case .green:  return "Default green"
        case .amber:  return "Amber"
        case .orange: return "Orange"
        case .cyan:   return "Cyan"
        case .red:    return "Red"
        case .white:  return "White"
        case .purple: return "Purple"
        case .blue:   return "Blue"
        }
    }

    /// Target color the renderer tints the glyph atlas with for this preset.
    public var color: RGBColor {
        switch self {
        case .green:  return RGBColor(red: 0.00, green: 0.67, blue: 0.00)
        case .amber:  return RGBColor(red: 1.00, green: 0.75, blue: 0.00)
        case .orange: return RGBColor(red: 1.00, green: 0.45, blue: 0.05)
        case .cyan:   return RGBColor(red: 0.00, green: 0.80, blue: 1.00)
        case .red:    return RGBColor(red: 0.88, green: 0.10, blue: 0.10)
        case .white:  return RGBColor(red: 0.80, green: 0.80, blue: 0.80)
        case .purple: return RGBColor(red: 0.75, green: 0.25, blue: 1.00)
        case .blue:   return RGBColor(red: 0.25, green: 0.50, blue: 1.00)
        }
    }
}
