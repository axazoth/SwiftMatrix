# Settings and persistence

How user preferences are modeled, persisted, and surfaced in each app.
The table in [`../ARCHITECTURE.md`](../ARCHITECTURE.md#persistence-per-platform-not-in-the-core)
sketches *which store goes where*; this page explains *how the value type
flows from a tap in the settings UI to bytes on disk and back*.

## The unified model

`Sources/MatrixCore/MatrixSettingsModel.swift` defines the value type
all three user-facing targets share:

```swift
public struct MatrixSettingsModel: Equatable, Sendable, Codable {
    public var mode: MatrixMode
    public var preset: ColorPreset
    public var customColor: RGBColor?    // nil = use preset; non-nil overrides
    public var showFailureBox: Bool
}
```

A few intentional design choices:

- **`Codable`.** Used for the `customColor` value (encoded as JSON into a
  `UserDefaults` `Data` value) and trivially available for any future
  iCloud sync / export / import.
- **`Equatable`.** Lets tests assert round-trip equality directly.
- **`customColor: RGBColor?`** rather than the older "`useCustom: Bool` +
  `customColor: NSColor`" pair the saver started with. A single optional
  is unambiguous and serializes cleanly.
- **`resolvedColor`** computed property returns `customColor ?? preset.color`.
  The renderer is always initialized with `resolvedColor`, so the
  preset/custom distinction never leaks past the platform layer.

## Persistence

Each platform persists the same model into a different store.

### iOS / tvOS — `UserDefaults.standard`

The simplest case. `MatrixSettingsModel.load(from:)` / `save(to:)` does
the key-by-key reads and writes:

```swift
let settings = MatrixSettingsModel.load()        // UserDefaults.standard
settings.save()                                   // UserDefaults.standard
```

`IOSSettings` and `TVOSSettings` are one-line typealiases of
`MatrixSettingsModel`. Existing call sites that used to read
`settings.preset` still work unchanged.

### macOS `.saver` — `ScreenSaverDefaults`

`ScreenSaverDefaults(forModuleWithName:)` returns a `UserDefaults`
subclass scoped to the saver bundle's preference domain (so the saver's
state is namespaced separately from any host app's `.standard` defaults).

`Apps/macOSSaver/MatrixSettings.swift` exposes the same load/save through
a `SaverSettings` enum:

```swift
enum SaverSettings {
    static let moduleName = "com.local.swiftmatrix.saver"
    static func load() -> MatrixSettingsModel { ... }
    static func save(_ model: MatrixSettingsModel) { ... }
}
```

The saver explicitly calls `defaults.synchronize()` after writing —
historically required by `ScreenSaverDefaults` for changes to be visible
to the host process. `UserDefaults.standard` on iOS/tvOS doesn't need it.

### macOS dev app — no persistence

The dev app boots a `MatrixRenderer()` with hard-coded defaults. It's
the iteration loop for the renderer; carrying settings doesn't earn its
weight. If you want to preview a specific look, edit the constructor
arguments and rebuild.

## UserDefaults key strings

Defined under `MatrixSettingsModel.Key`:

| Constant | String | Notes |
|----------|--------|-------|
| `Key.mode` | `"mode"` | `MatrixMode` rawValue |
| `Key.preset` | `"colorPreset"` | `ColorPreset` rawValue |
| `Key.customColor` | `"customColor"` | JSON-encoded `RGBColor` `Data` |
| `Key.showFailureBox` | `"showFailureBox"` | `Bool` |

Pinned in `MatrixSettingsModelTests.testKey_stringsAreStable` —
renaming any of these would silently reset existing users' preferences
on next launch.

## The `customColor` story

### How it's set

Each platform's settings UI has a "Custom…" entry in its color list:

| Platform | UI |
|----------|------|
| iOS | `SettingsViewController` adds a Custom row that opens `UIColorPickerViewController` (iOS 14+). |
| tvOS | Custom row pushes a `TVColorPickerViewController` — three focusable R/G/B `−`/`+` steppers (tvOS doesn't have a UIKit color picker; `UISlider` is also unavailable). |
| macOS .saver | Configure sheet's preset popup gets a "Custom…" entry after the 7 presets; selecting it reveals an `NSColorWell`. |

Picking a named preset clears `customColor`. Picking Custom (or moving
the picker) sets it. The two are mutually exclusive at the UI level.

### How it's resolved

The renderer never looks at `preset` and `customColor` separately. It
takes `settings.resolvedColor`:

```swift
matrixView = MatrixUIView(targetColor: settings.resolvedColor, ...)
```

And on every save, the platform re-creates the renderer with the new
resolved color. (Color changes don't try to live-update — switching
color means rebuilding the glyph atlas, which is cheap enough to do
on every save.)

### How it's serialized

`save(to:)` encodes the `RGBColor` to JSON and writes the resulting
`Data` to UserDefaults. When `customColor` is `nil`, the key is removed
entirely so subsequent loads see `nil` and not a stale ghost. Corrupted
data (e.g., a hand-edited plist) falls back to `nil` via the silent
`try?` decode — there's a regression test covering that path.

## Why the dev app skips this

`Apps/macOS/AppDelegate.swift` and `Apps/macOS/ViewController.swift`
don't persist anything. The dev app is for tweaking the renderer
quickly; settings would just be one more thing to revert before
committing.

## Migration notes

The current model is the *result* of a small refactor. Previous shape:

- The model was per-platform (`IOSSettings`, `TVOSSettings`, and a more
  complex `SaverSettings` with `useCustom: Bool` and an NSKeyedArchiver-
  archived `NSColor`).
- The saver-specific NSColor data is no longer read or written. Existing
  saver users who set a custom color before this change will see the
  custom flag reset to "use preset" on next launch. Since the app is
  pre-release, this is acceptable.

If we ever ship and then need to evolve `MatrixSettingsModel`, the
forward-compatible approach is:

- New fields with default values on add — old persisted data round-trips
  through with the new field at its default.
- For rename / restructure, write a one-time migration in `load(from:)`
  that reads the old keys and removes them after upgrading.

## Future: per-window settings (deferred)

If multi-window support lands on the macOS dev app, the persistence shape
has to split:

- **Per-window settings** (mode, color preset, custom color,
  background opacity, `showFailureBox`) — keyed by a UUID assigned per
  window. Likely scheme: `windowID.<UUID>.<key>` in
  `UserDefaults.standard`, or a dedicated `UserDefaults(suiteName:)`
  per window.
- **Process-global host settings** (`hostPresence` — Dock vs. menu
  bar) — kept under their current top-level keys (or moved under a
  `host.*` prefix) because they map to `NSApp.setActivationPolicy` and
  the `NSStatusBar` status item, both of which are process-wide.

`MatrixSettingsModel` would shrink to per-window fields; `hostPresence`
moves into its own `HostSettings` struct (or stays as loose keys). The
existing `.matrixSettingsDidChange` notification needs to grow a
window-ID scope so each `MatrixView` only reacts to changes for its
own window.

Saver and iOS/tvOS persistence stay single-instance — multi-window is
a dev-app-only concept. The MatrixCore model would still need to
support both single- and multi-instance hosts; the cleanest path is to
keep `MatrixSettingsModel` as the per-window unit on macOS and the
whole-process unit on the other platforms, with no API change to the
type itself.

## Where to read next

- For the value type itself, see
  [`../Sources/MatrixCore/MatrixSettingsModel.swift`](../Sources/MatrixCore/MatrixSettingsModel.swift).
- For the saver's configure sheet UI, see
  [`../Apps/macOSSaver/MatrixSettings.swift`](../Apps/macOSSaver/MatrixSettings.swift).
- For round-trip test coverage, see
  [`testing.md`](testing.md) and
  [`../Tests/MatrixCoreTests/MatrixSettingsModelTests.swift`](../Tests/MatrixCoreTests/MatrixSettingsModelTests.swift).
