//
//  DevDebugSettings.swift
//  SwiftMatrix (macOS shared, used only by the dev app)
//
//  Persistent storage for runtime-tunable renderer knobs that aren't part
//  of the user-facing MatrixSettingsModel. The dev app's Settings window
//  shows sliders for these (in DEBUG builds only) so we can play with
//  values and decide whether any of them are worth promoting into the real
//  cross-platform settings.
//
//  Removal recipe (when we decide what to keep):
//    1. Delete this file.
//    2. Remove the `showDebugKnobs` parameter + Debug section from
//       MatrixSettingsWindowController.swift.
//    3. Remove the #if DEBUG block in AppDelegate that passes
//       `showDebugKnobs: true`.
//    4. Remove the apply/observe code in MatrixView.swift.
//    5. Revert MatrixModel.{fadeFactor,spawnProbability,glyphChurn} to
//       `let` and drop the corresponding passthrough properties on
//       MatrixRenderer (`fadeFactor`, `spawnProbability`, `glyphChurn`).
//       (The renderer's `fps`, `boxIntervalTicks`, `boxVisibleTicks` are
//       legitimate public knobs and stay.)
//
//  Persisted under separate UserDefaults keys (DevDebug.* prefix) so this
//  storage can disappear without touching MatrixSettingsModel's format.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import CoreGraphics
import Foundation

/// Snapshot of the dev-only renderer knobs persisted in
/// `UserDefaults.standard`. Each knob mirrors a MatrixCore default; reading
/// from a fresh install (or after `reset()`) yields the unmodified
/// MatrixCore behavior.
struct DevDebugSettings: Equatable {
    /// Per-tick probability that an unoccupied column spawns a new drop.
    /// MatrixModel default 0.02. Slider range 0.001…0.20.
    var spawnProbability: Double = 0.02
    /// Per-tick brightness multiplier for fade-out. MatrixModel default
    /// 0.92. Slider range 0.70…0.99 (higher = longer trails).
    var fadeFactor: CGFloat = 0.92
    /// Per-tick probability that a lit cell picks a new random glyph.
    /// MatrixModel default 0.04. Slider range 0.0…0.30.
    var glyphChurn: Double = 0.04
    /// Tick rate of the dev app's render loop. MatrixRenderer default 18.
    /// Slider range 6…60. (iOS/tvOS/saver use their own clocks; this knob
    /// only affects the dev-app preview.)
    var fps: Double = 18.0
    /// Ticks between successive showings of the SYSTEM FAILURE box.
    /// MatrixRenderer default 400. Slider range 60…2000. (No visible
    /// effect unless the SYSTEM FAILURE overlay setting is on.)
    var boxIntervalTicks: Int = 400
    /// Ticks the SYSTEM FAILURE box stays visible per appearance.
    /// MatrixRenderer default 72. Slider range 12…300.
    var boxVisibleTicks: Int = 72

    /// MatrixCore-default values. Used by the Reset button.
    static let defaults = DevDebugSettings()

    private enum Key {
        static let spawnProbability = "DevDebug.spawnProbability"
        static let fadeFactor       = "DevDebug.fadeFactor"
        static let glyphChurn       = "DevDebug.glyphChurn"
        static let fps              = "DevDebug.fps"
        static let boxIntervalTicks = "DevDebug.boxIntervalTicks"
        static let boxVisibleTicks  = "DevDebug.boxVisibleTicks"
    }

    static func load(from defaults: UserDefaults = .standard) -> DevDebugSettings {
        // Every value is clamped to its slider range on the way in. These
        // knobs feed `1.0 / fps` timer intervals and tick counters, so a
        // corrupted or hand-edited plist (fps = 0, NaN, negative tick
        // counts) must not be able to stall or crash the render loop. The
        // min/max comparisons also reject NaN (clamping it to the floor).
        func clamp<T: Comparable>(_ v: T, _ lo: T, _ hi: T) -> T { min(hi, max(lo, v)) }
        var s = DevDebugSettings()
        if defaults.object(forKey: Key.spawnProbability) != nil {
            s.spawnProbability = clamp(defaults.double(forKey: Key.spawnProbability), 0.001, 0.20)
        }
        if defaults.object(forKey: Key.fadeFactor) != nil {
            s.fadeFactor = clamp(CGFloat(defaults.double(forKey: Key.fadeFactor)), 0.70, 0.99)
        }
        if defaults.object(forKey: Key.glyphChurn) != nil {
            s.glyphChurn = clamp(defaults.double(forKey: Key.glyphChurn), 0.0, 0.30)
        }
        if defaults.object(forKey: Key.fps) != nil {
            s.fps = clamp(defaults.double(forKey: Key.fps), 6.0, 60.0)
        }
        if defaults.object(forKey: Key.boxIntervalTicks) != nil {
            s.boxIntervalTicks = clamp(defaults.integer(forKey: Key.boxIntervalTicks), 60, 2000)
        }
        if defaults.object(forKey: Key.boxVisibleTicks) != nil {
            s.boxVisibleTicks = clamp(defaults.integer(forKey: Key.boxVisibleTicks), 12, 300)
        }
        return s
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(spawnProbability,    forKey: Key.spawnProbability)
        defaults.set(Double(fadeFactor),  forKey: Key.fadeFactor)
        defaults.set(glyphChurn,          forKey: Key.glyphChurn)
        defaults.set(fps,                 forKey: Key.fps)
        defaults.set(boxIntervalTicks,    forKey: Key.boxIntervalTicks)
        defaults.set(boxVisibleTicks,     forKey: Key.boxVisibleTicks)
    }

}

extension Notification.Name {
    /// Posted when a debug knob changes. Object is the new
    /// `DevDebugSettings`. The dev app's MatrixView observes this and
    /// applies the values to its renderer for live tuning.
    static let devDebugSettingsDidChange = Notification.Name("DevDebugSettingsDidChange")
}
