//
//  MatrixSettings.swift
//  SwiftMatrix (macOS .saver bundle only)
//
//  Persistent settings for the screensaver. The cross-platform settings shape
//  (mode, preset, customColor override, failure-box flag) lives in
//  MatrixSettingsModel inside MatrixCore. This file is a thin namespace that
//  scopes load/save to the saver's own ScreenSaverDefaults bundle.
//
//  The configure-sheet UI lives in
//  Apps/macOSShared/MatrixSettingsWindowController.swift so the dev app and
//  the .saver share one settings UI surface.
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

import Cocoa
import ScreenSaver
import MatrixCore

/// Thin namespace coupling the saver's bundle-keyed `ScreenSaverDefaults` to
/// the cross-platform `MatrixSettingsModel`.
enum SaverSettings {
    /// The screensaver host (`legacyScreenSaver.appex`) keys preferences by
    /// the saver bundle's identifier. We read it from the loaded bundle
    /// rather than hardcoding so swapping `BUNDLE_ID_PREFIX` in `project.yml`
    /// (Phase 4 / Apple Developer Program enrollment) automatically follows
    /// through. `Bundle.main` here is the appex, not the saver — use
    /// `Bundle(for:)` against any class defined in this bundle.
    static var moduleName: String {
        Bundle(for: MatrixSaverView.self).bundleIdentifier
            ?? "dev.axazoth.swiftmatrix.saver"
    }

    /// The saver's bundle-keyed defaults — shared by every `MatrixSaverView`
    /// instance (one per display), which is what lets them coordinate the
    /// synced random color.
    static var defaults: UserDefaults {
        ScreenSaverDefaults(forModuleWithName: moduleName) ?? .standard
    }

    static func load() -> MatrixSettingsModel {
        MatrixSettingsModel.load(from: defaults)
    }

    static func save(_ model: MatrixSettingsModel) {
        let d = defaults
        model.save(to: d)
        d.synchronize()
    }
}
