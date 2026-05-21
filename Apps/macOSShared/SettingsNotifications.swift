//
//  SettingsNotifications.swift
//  SwiftMatrix (macOS shared)
//
//  Notification.Name extensions for cross-target settings events. Lives in
//  macOSShared so the shared `MatrixSettingsWindowController` can post them
//  without depending on the dev-app-only `MacOSSettings.swift`.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import Foundation

extension Notification.Name {
    /// Posted by `MatrixSettingsWindowController` when the user commits a
    /// new model (via OK) *or* live-previews a continuous knob (currently
    /// just the background-opacity slider). Observers in the dev app
    /// (`MatrixView`) live-swap their renderer to reflect the new model.
    /// `object` is the `MatrixSettingsModel` to apply.
    static let matrixSettingsDidChange = Notification.Name("MatrixSettingsDidChange")
}
