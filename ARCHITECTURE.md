# Architecture

This document explains *why* the repo is laid out the way it is. For *what
goes where*, see the layout diagram in [`README.md`](README.md).

## Goals

1. **One render pipeline, four destinations.** macOS app, macOS `.saver`,
   iOS/iPadOS, tvOS — all should produce visually identical matrix rain
   from the same model + glyph atlas.
2. **No platform leakage in the core.** A future Linux or visionOS port
   should not need to refactor the core; only add a new platform layer.
3. **Distribution-ready manifests in-repo.** Privacy manifests, encryption
   export declarations, and per-platform plist conventions are in the repo,
   not improvised later.
4. **Don't fight Xcode.** Xcode is the friendliest signing/archiving tool
   for Apple platforms, but its `.xcodeproj` is a hostile hand-edit format
   in a multi-target setup. XcodeGen lets us declare targets in YAML and
   regenerate the project deterministically.

## Layered structure

```
┌──────────────────────────────────────────────────────────────────┐
│ Apps/macOS, Apps/macOSSaver, Apps/iOS, Apps/tvOS                 │  ← per-platform
│  AppDelegate, ScreenSaverView, UIView, settings UI, credits VC  │     UI + lifecycle
│  TVColorPickerViewController (tvOS — no UIColorPicker exists)   │
└──────────────────────────────────────────────────────────────────┘
                               │
                               │ depends on
                               ▼
┌──────────────────────────────────────────────────────────────────┐
│ Apps/macOSShared (NSColor↔RGBColor, CreditsWindowController)     │  ← thin platform
│ Apps/UIKitShared  (UIColor↔RGBColor, MatrixUIView,               │     bridges +
│                    CreditsViewController)                        │     shared VCs
└──────────────────────────────────────────────────────────────────┘
                               │
                               │ depends on
                               ▼
┌──────────────────────────────────────────────────────────────────┐
│ Sources/MatrixCore  (Swift Package, local)                       │  ← rendering
│  MatrixModel  Drop  Cell  GlyphAtlas  MatrixRenderer             │     pipeline +
│  MatrixMode  ColorPreset  RGBColor                               │     shared model
│  MatrixSettingsModel  (mode, preset, customColor?, failureBox)   │     (no UIKit /
│  Acknowledgements     (loads bundled THIRD_PARTY_NOTICES.md)     │      AppKit)
│  Resources/matrix1.png, Resources/THIRD_PARTY_NOTICES.md         │
└──────────────────────────────────────────────────────────────────┘
                               │
                               │ depends on
                               ▼
                        Foundation, CoreGraphics, ImageIO
```

The core only imports `Foundation`, `CoreGraphics`, and `ImageIO`. Those
three are available identically on every Apple platform we ship to (and on
Linux via swift-corelibs-foundation if we ever need to test there).

### Why a Swift Package and not an Xcode framework target?

- **Resource bundling is automatic.** `swift package` knows about
  `Resources/matrix1.png` and generates `Bundle.module`. No build phase
  to forget when adding a new platform target.
- **Tests are first-class.** `swift test` runs MatrixCore tests without
  Xcode at all — useful in CI and during refactors.
- **Cross-platform module by construction.** SPM's `platforms:` declaration
  forces us to pick deployment targets up front, and the build will fail
  fast if we accidentally use an iOS-only API.

### Why a separate `MatrixUIView` shared by iOS and tvOS?

UIKit is largely the same API surface on both. `MatrixUIView` lives in
`Apps/UIKitShared` and is added to both the iOS and tvOS targets via
XcodeGen target membership. The two platforms differ in:

- **Input.** iOS uses `UILongPressGestureRecognizer`; tvOS uses a
  `UITapGestureRecognizer` keyed to `UIPress.PressType.playPause`.
- **Idle behavior.** tvOS dims the display after inactivity; the tvOS
  AppDelegate sets `application.isIdleTimerDisabled = true`.
- **Settings UX.** iOS uses `.insetGrouped`; tvOS uses `.grouped` and
  larger swatches because the focus engine is harder to navigate at iPhone
  scale.

These per-platform concerns live in the platform's `RootViewController` and
`SettingsViewController`; the rendering view is shared.

## Coordinate-system gotcha

`MatrixRenderer` was originally written for `NSView` (whose `CGContext`
defaults to y=0 at the bottom — CG-native). UIKit pre-flips the draw
context so y=0 is at the top.

If we handed the UIKit context straight to the renderer, the rain would
fall *upward* and the glyphs themselves would be drawn upside-down (because
`CGContext.draw(image:in:)` honours the CTM). The fix is in
[`MatrixUIView.draw(_:)`](Apps/UIKitShared/MatrixUIView.swift):

```swift
ctx.translateBy(x: 0, y: bounds.height)
ctx.scaleBy(x: 1, y: -1)
renderer.render(in: ctx, bounds: bounds)
```

We undo UIKit's flip before invoking the renderer, so the renderer sees a
y-up context just like macOS provides natively. Glyph orientation matches
the source PNG.

## Color model and the Carbon name collision

`MatrixCore.RGBColor` is a small `(red, green, blue, alpha)` struct so the
core doesn't need `NSColor` (AppKit) or `UIColor` (UIKit). Each platform
layer provides bridging extensions.

**Watch out:** Carbon (which AppKit imports transitively on macOS) defines
its own `RGBColor` struct — a legacy QuickDraw type with `unsigned short`
components. In any macOS source file that imports both `Cocoa` and
`MatrixCore`, the bare name `RGBColor` is ambiguous. We work around this by
qualifying with the module name:

```swift
extension MatrixCore.RGBColor { ... }     // not: extension RGBColor
let c: MatrixCore.RGBColor = ...           // not: RGBColor
```

This only matters in `Apps/macOSShared/NSColor+RGBColor.swift` and
`Apps/macOSSaver/MatrixSettings.swift`. UIKit (iOS/tvOS) doesn't import
Carbon, so the bare `RGBColor` reference works there.

## Persistence: shared value type, per-platform store

`MatrixCore.MatrixSettingsModel` is the single value type all targets
share — `(mode, preset, customColor?, showFailureBox)`. It is `Codable`,
has a `load(from:)` / `save(to:)` pair against any `UserDefaults`, and
exposes a `resolvedColor` computed property that returns
`customColor ?? preset.color`. See
[`docs/settings-and-persistence.md`](docs/settings-and-persistence.md)
for the field-by-field walkthrough.

Each platform points the model at a different store:

| Target                    | Store                                                         |
|---------------------------|---------------------------------------------------------------|
| `SwiftMatrixSaver`        | `ScreenSaverDefaults(forModuleWithName:)` — per-screensaver   |
| `SwiftMatrix-iOS`         | `UserDefaults.standard` (typealiased as `IOSSettings`)        |
| `SwiftMatrix-tvOS`        | `UserDefaults.standard` (typealiased as `TVOSSettings`)       |
| `SwiftMatrix` (macOS app) | none — uses MatrixCore defaults; it's a dev preview app      |

Lifting the value type into the core (instead of duplicating it across
three platform structs) gives us:

- One regression test target (`MatrixCoreTests`) that covers UserDefaults
  round-trips, Codable round-trips, and key-string stability for all
  three apps.
- Coherent semantics for `customColor` across platforms — the renderer
  is always initialized with `settings.resolvedColor`, so preset / custom
  never leaks past the platform layer.

UI surfaces for the settings remain per-platform because the storage
primitive *and* the UI affordances differ — System Settings configure-
sheet on macOS, `UIColorPickerViewController` on iOS, hand-rolled R/G/B
steppers on tvOS (UIKit's color picker and `UISlider` are both
unavailable there).

## Project file generation

The Xcode project is **not** checked in. `project.yml` is the source of
truth; running `xcodegen generate` produces `SwiftMatrix.xcodeproj/`. This
buys us:

- Deterministic, reviewable diffs for project-structure changes.
- No merge conflicts in `project.pbxproj`.
- Adding a new platform target = a few lines in `project.yml` + a new
  `Apps/<platform>/` directory; no Xcode UI dance.

The downside is one extra setup step (`brew install xcodegen` once,
`xcodegen generate` after every structural change). It pays for itself the
first time you'd otherwise have to merge a `pbxproj` conflict.

## Build matrix

| Target              | SDK            | Min OS  |
|---------------------|----------------|---------|
| `SwiftMatrix`       | macosx         | 12.0    |
| `SwiftMatrixSaver`  | macosx         | 12.0    |
| `SwiftMatrix-iOS`   | iphoneos       | 15.0    |
| `SwiftMatrix-tvOS`  | appletvos      | 15.0    |

Deployment targets are conservative — iOS 15 covers iPhone 6s (released
2015), tvOS 15 covers Apple TV HD 4th gen (2015), macOS 12 covers everything
back to 2017. The renderer doesn't use anything that would force higher
floors.
