//
//  MacOSSettings.swift
//  SwiftMatrix (macOS dev app)
//
//  Settings for the macOS dev app are the cross-platform MatrixSettingsModel
//  persisted to UserDefaults.standard. Mirrors IOSSettings / TVOSSettings.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import Foundation
import MatrixCore

typealias MacOSSettings = MatrixSettingsModel

// `.matrixSettingsDidChange` is declared in `Apps/macOSShared/` so the
// shared `MatrixSettingsWindowController` can post it without depending on
// dev-app-only code. See `MatrixSettingsWindowController.swift`.
