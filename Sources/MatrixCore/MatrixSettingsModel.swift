//
//  MatrixSettingsModel.swift
//  MatrixCore
//
//  Platform-neutral settings value type — mode, color preset, custom
//  color override, background opacity, and the SYSTEM FAILURE overlay
//  flag. Each platform persists this model to its own backing store:
//  `UserDefaults.standard` on iOS, tvOS, and the macOS dev app;
//  `ScreenSaverDefaults(forModuleWithName:)` on the .saver. The model
//  lives in MatrixCore so all four targets agree on the key strings
//  and so the persistence round-trip is testable from the MatrixCore
//  unit-test suite.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import Foundation

/// Where the macOS dev app surfaces itself to the user. Mutually exclusive:
/// either the app has a Dock icon (regular activation, no menu-bar status
/// item) or it lives as a menu-bar status item (accessory activation, no
/// Dock icon). Earlier revisions exposed these as two independent
/// checkboxes; that allowed the footgun of "no Dock + no menu bar = no
/// control surface" and the redundant "Dock + menu bar = duplicated entry
/// points". Field persists but has no effect on iOS, tvOS, or the saver.
public enum HostPresence: String, CaseIterable, Sendable, Codable {
    case dock
    case menuBar

    /// Human-readable label shown in settings UI.
    public var displayName: String {
        switch self {
        case .dock:    return "Dock"
        case .menuBar: return "Menu Bar"
        }
    }
}

/// Cross-platform settings the user can adjust from each app's settings UI.
public struct MatrixSettingsModel: Equatable, Sendable, Codable {
    /// Which glyph set the rain pulls from.
    public var mode: MatrixMode
    /// Which color preset the rain is tinted with. Ignored when
    /// `customColor` is non-nil.
    public var preset: ColorPreset
    /// User-picked override color. When non-nil, the renderer uses this
    /// instead of `preset.color`. The settings UI surfaces this as a
    /// "Custom…" entry alongside the preset list.
    public var customColor: RGBColor?
    /// Opacity of the renderer's background fill in `[0, 1]`. `1.0` is the
    /// historical solid-black background. Values < 1 require the host view
    /// + window to be transparent for the translucency to actually show
    /// through — currently only the macOS dev app wires that up; iOS/tvOS
    /// and the saver render full-screen on opaque surfaces, so this knob
    /// is effectively no-op there even if persisted.
    public var backgroundOpacity: Double
    /// If `true`, periodically draws the xmatrix "SYSTEM FAILURE" overlay.
    public var showFailureBox: Bool
    /// macOS-only. Selects Dock-icon vs menu-bar-status-item presentation
    /// of the dev app. Field persists but has no effect on iOS, tvOS, or
    /// the saver.
    public var hostPresence: HostPresence

    public init(mode: MatrixMode = .matrix,
                preset: ColorPreset = .green,
                customColor: RGBColor? = nil,
                backgroundOpacity: Double = 1.0,
                showFailureBox: Bool = false,
                hostPresence: HostPresence = .dock) {
        self.mode = mode
        self.preset = preset
        self.customColor = customColor
        self.backgroundOpacity = backgroundOpacity
        self.showFailureBox = showFailureBox
        self.hostPresence = hostPresence
    }

    /// The defaults a fresh install starts with.
    public static let `default` = MatrixSettingsModel()

    /// Resolves to `customColor` when set, otherwise the active preset's
    /// color. This is what the renderer should be initialized with.
    public var resolvedColor: RGBColor {
        customColor ?? preset.color
    }

    /// UserDefaults key strings. Shared across platforms so persisted
    /// preferences round-trip identically regardless of which app wrote them.
    public enum Key {
        public static let mode              = "mode"
        public static let preset            = "colorPreset"
        public static let customColor       = "customColor"      // JSON-encoded RGBColor
        public static let backgroundOpacity = "backgroundOpacity"
        public static let showFailureBox    = "showFailureBox"
        public static let hostPresence      = "hostPresence"
    }

    // MARK: - UserDefaults persistence

    /// Reads a `MatrixSettingsModel` from `defaults`. Missing/invalid values
    /// fall through to `MatrixSettingsModel.default`.
    public static func load(from defaults: UserDefaults = .standard) -> MatrixSettingsModel {
        let mode   = MatrixMode(rawValue:   defaults.string(forKey: Key.mode)   ?? "") ?? Self.default.mode
        let preset = ColorPreset(rawValue: defaults.string(forKey: Key.preset) ?? "") ?? Self.default.preset
        let custom: RGBColor? = {
            guard let data = defaults.data(forKey: Key.customColor) else { return nil }
            return try? JSONDecoder().decode(RGBColor.self, from: data)
        }()
        // Distinguish "missing" (use default 1.0) from "set to 0.0".
        let opacity: Double = (defaults.object(forKey: Key.backgroundOpacity) != nil)
            ? min(1.0, max(0.0, defaults.double(forKey: Key.backgroundOpacity)))
            : Self.default.backgroundOpacity
        // bool(forKey:) returns false when missing — that matches the default.
        let showFailureBox = defaults.bool(forKey: Key.showFailureBox)
        let presence = HostPresence(rawValue: defaults.string(forKey: Key.hostPresence) ?? "")
            ?? Self.default.hostPresence
        return MatrixSettingsModel(mode: mode, preset: preset,
                                   customColor: custom,
                                   backgroundOpacity: opacity,
                                   showFailureBox: showFailureBox,
                                   hostPresence: presence)
    }

    /// Writes this model to `defaults`. Does not call `synchronize()` — the
    /// caller decides whether that's needed (the .saver, e.g., does).
    public func save(to defaults: UserDefaults = .standard) {
        defaults.set(mode.rawValue,         forKey: Key.mode)
        defaults.set(preset.rawValue,       forKey: Key.preset)
        defaults.set(backgroundOpacity,     forKey: Key.backgroundOpacity)
        defaults.set(showFailureBox,        forKey: Key.showFailureBox)
        defaults.set(hostPresence.rawValue, forKey: Key.hostPresence)
        if let custom = customColor, let data = try? JSONEncoder().encode(custom) {
            defaults.set(data, forKey: Key.customColor)
        } else {
            defaults.removeObject(forKey: Key.customColor)
        }
    }
}
