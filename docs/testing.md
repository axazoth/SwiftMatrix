# Testing

How the SwiftMatrix test suite is organized, what it covers, and what
the conventions are for adding more.

## Quick reference

- Run the suite: `swift test` (from repo root). Runs in ~0.7s.
- All tests live in [`../Tests/MatrixCoreTests/`](../Tests/MatrixCoreTests).
- 76 tests across 7 files at last count.
- No Xcode test targets — everything goes through the SPM package.

## Layout

```
Tests/MatrixCoreTests/
├── AcknowledgementsTests.swift       # bundled NOTICES resource + content asserts
├── EnumStabilityTests.swift          # MatrixMode / ColorPreset rawValue + values pinning
├── GlyphAtlasTests.swift             # encoding bounds, recolor, palette ordering
├── MatrixModelTests.swift            # step() dynamics, brightness bounds, head invariants
├── MatrixRendererTests.swift         # init, tick, render-into-CGContext, failure-box cycle
├── MatrixSettingsModelTests.swift    # Codable + UserDefaults round-trips
└── RGBColorTests.swift               # construction, defaults, Equatable, Codable, cgColor
```

One file per concept. New tests for an existing concept go into that
file; truly new concepts get a new file (and a one-line summary added to
the table above).

## What's covered

### Model correctness
- Grid reset clamps non-positive sizes to 1.
- Cell brightness stays in `[0, 1]` across 500 ticks on a saturated grid.
- At most one head per column per tick (xmatrix invariant).
- Encoding switch: every newly-written head picks from the active
  encoding.
- Glyph indices stay inside the active encoding for lit cells.

### Atlas / rendering
- ASCII → atlas index mapping correct across the printable range.
- "SYSTEM FAILURE" atlas indices regression-locked so an atlas
  renumbering can't silently corrupt the overlay.
- All mode encodings keep their indices within `[0, cols*rows)`.
- Atlas initializes for every preset color (smoke test for the recolor
  algorithm).
- Failure-box palette is mirror-symmetric (5 stops, dark→mid→bright→mid→dark).
- Renderer doesn't crash on zero bounds, oversized bounds, or repeated
  resizes.

### Settings / persistence
- `MatrixSettingsModel` Codable round-trip across every
  (mode × preset × failureBox × customColor) combo.
- `MatrixSettingsModel` UserDefaults round-trip via an isolated suite
  name (one suite per test → no system pollution).
- `customColor` becomes `nil` after save when not set; the persisted key
  is actively removed.
- Corrupted `customColor` data falls back to `nil` rather than
  surfacing the error.
- Rawvalue + key-string regression locks for `MatrixMode` /
  `ColorPreset` — preventing accidental UserDefaults breakage on
  existing installs.

### Bundled resources
- `Acknowledgements.text` is non-empty, isn't the fallback string,
  contains "Gaucho", "BSD 3-Clause", "xscreensaver", "Jamie Zawinski",
  and the pinned `1999-2018` xmatrix year range.

## What's *not* covered (and why)

| Gap | Why |
|-----|-----|
| Visual / pixel-level rendering | No platform-test target to render and snapshot. The `MatrixRenderer` does render into an in-memory `CGContext` in tests, but we don't compare pixel output. Catching a visual regression still requires running the apps on a sim/device. |
| Platform settings types | `IOSSettings` / `TVOSSettings` / `SaverSettings` aren't directly tested — they're typealiases / thin wrappers over the tested `MatrixSettingsModel`. The non-trivial saver wrapper writes through to the same model. |
| `MatrixUIView` / `MatrixView` (NSView) | Both are <30 lines of platform glue around `MatrixRenderer`. Testing would require booting a UIWindow / NSWindow in a host test target — not earning its weight for the line count. |
| `CreditsViewController` / `CreditsWindowController` | UIKit/AppKit container views around a bundled string. Tested indirectly: `Acknowledgements.text` is asserted in unit tests; the layout is verified manually on first run. |

The first three are the candidates if/when we add Xcode-hosted test
targets. The fourth never will be.

## Conventions

### Isolated UserDefaults suites

For any test that touches `UserDefaults`, use a per-test suite:

```swift
override func setUp() {
    super.setUp()
    suiteName = "MyTests.\(UUID().uuidString)"
    defaults = UserDefaults(suiteName: suiteName)
}

override func tearDown() {
    defaults.removePersistentDomain(forName: suiteName)
    super.tearDown()
}
```

This guarantees:
- Tests don't see each other's writes.
- Tests don't pollute the real user's preferences.
- Running the suite repeatedly produces identical results.

`MatrixSettingsModel.load(from:)` and `save(to:)` accept any
`UserDefaults`, so this works without any production-code seams.

### Regression locks vs. invariants

Two patterns to be aware of:

- **Regression locks** assert specific *values* the codebase has
  promised externally — `ColorPreset.green.color`, `MatrixMode.matrix.rawValue`,
  `MatrixSettingsModel.Key.preset`. Changing the value (intentionally)
  means updating the test in the same commit. The test exists so that
  *unintentional* changes are loud.

- **Invariants** assert *properties* that should always hold —
  "brightness stays in [0,1]", "at most one head per column per tick".
  These survive value tweaks and catch a different class of bug.

Use both. Errors against the first class point at a deliberate change
that lost its update; errors against the second class point at logic
bugs.

### Randomness-aware tests

`MatrixModel.step()` uses `Double.random`. Tests that assert on emergent
behavior (drops spawn, encoding switch propagates) sample across many
ticks rather than relying on a single snapshot:

```swift
var observed = 0
for _ in 0..<2000 {
    m.step()
    for cell in m.cells where cell.isHead { observed += 1 }
}
XCTAssertGreaterThan(observed, 0)
```

If you need deterministic randomness later (e.g., for snapshot tests),
add a seeded RNG abstraction inside `MatrixModel`. Today's tests don't
need it.

## Adding a test

1. Find the right file in the layout table above. Add a new file only if
   you're starting a new conceptual area.
2. Name the test `test<Subject>_<expectedBehavior>`. The existing names
   are descriptive enough that a CI log read top-to-bottom is
   self-documenting.
3. If the behavior is a regression-lock, leave a one-line comment
   explaining *why* the exact value matters (typically "existing
   installs persist this rawValue" or "downstream code parses this").
4. Run `swift test` — should still be under a second.

## CI considerations

There's no CI configured yet. When we add one (likely GitHub Actions),
the matrix would look like:

```yaml
jobs:
  unit:
    runs-on: macos-15            # for swift test
    steps:
      - run: swift test
  build:
    runs-on: macos-15
    strategy:
      matrix:
        scheme: [SwiftMatrix, SwiftMatrixSaver, SwiftMatrix-iOS, SwiftMatrix-tvOS]
    steps:
      - run: xcodegen generate
      - run: xcodebuild -scheme ${{ matrix.scheme }} build CODE_SIGNING_ALLOWED=NO
```

(Notional — not yet checked in.)
