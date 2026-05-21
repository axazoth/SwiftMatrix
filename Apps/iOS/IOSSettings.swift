//
//  IOSSettings.swift
//  SwiftMatrix-iOS
//
//  iOS settings are just the cross-platform MatrixSettingsModel persisted to
//  `UserDefaults.standard`. The typealias keeps existing call-sites readable
//  ("IOSSettings.load()") while moving the real type into MatrixCore where
//  it can be unit-tested.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import Foundation
import MatrixCore

typealias IOSSettings = MatrixSettingsModel
