//
//  MatrixSaverView.swift
//  SwiftMatrix (macOS .saver bundle)
//
//  ScreenSaverView subclass. Hosted by macOS's legacyScreenSaver.appex.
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
import ScreenSaver
import MatrixCore

/// `@objc(MatrixSaverView)` makes the class discoverable by NSPrincipalClass
/// under its bare name (otherwise Swift's module-mangled name would be needed).
@objc(MatrixSaverView)
class MatrixSaverView: ScreenSaverView {
    private let renderer: MatrixRenderer
    private var sheetController: MatrixSettingsWindowController?

    override init?(frame: NSRect, isPreview: Bool) {
        let settings = SaverSettings.load()
        let r = MatrixRenderer(targetColor: settings.resolvedColor,
                               encoding: settings.mode.encoding)
        r.failureBoxEnabled = settings.showFailureBox
        self.renderer = r
        super.init(frame: frame, isPreview: isPreview)
        animationTimeInterval = 1.0 / renderer.fps
    }

    required init?(coder: NSCoder) {
        let settings = SaverSettings.load()
        let r = MatrixRenderer(targetColor: settings.resolvedColor,
                               encoding: settings.mode.encoding)
        r.failureBoxEnabled = settings.showFailureBox
        self.renderer = r
        super.init(coder: coder)
        animationTimeInterval = 1.0 / renderer.fps
    }

    override func draw(_ rect: NSRect) {
        super.draw(rect)
        renderer.ensureSized(for: bounds)
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        renderer.render(in: ctx, bounds: bounds)
    }

    /// ScreenSaverView's own animation tick — fires every animationTimeInterval.
    override func animateOneFrame() {
        renderer.tickOnce()
        setNeedsDisplay(bounds)
    }

    override var hasConfigureSheet: Bool { true }

    override var configureSheet: NSWindow? {
        // Recreate per show so the sheet always reflects current persisted
        // state (the saver host can re-enter the configure flow at any time).
        sheetController = MatrixSettingsWindowController(
            settings: SaverSettings.load(),
            onCommit: { SaverSettings.save($0) })
        return sheetController?.window
    }
}
