# Rendering pipeline

This page traces a single frame from a clock tick to pixels on screen.
For *why* the pipeline is shaped this way, see
[`../ARCHITECTURE.md`](../ARCHITECTURE.md). For the platform-specific glue
that hands a `CGContext` to the renderer, see
[`platform-gotchas.md`](platform-gotchas.md).

## The three core types

`Sources/MatrixCore/` has three types that do all the work:

| Type | Responsibility |
|------|----------------|
| `MatrixModel` | Pure simulation — owns a 2D `Cell` grid and a list of `Drop`s. `step()` advances one tick. No drawing, no UIKit/AppKit. |
| `GlyphAtlas` | Loads `matrix1.png`, re-tints it to the target color (xmatrix's recolor algorithm), and slices it into per-glyph `CGImage`s. |
| `MatrixRenderer` | Owns one `MatrixModel` + one `GlyphAtlas`. Exposes `tickOnce()` and `render(in:bounds:)` for the platform layer to call. |

`MatrixRenderer` is the only thing the platform layer touches. iOS/tvOS
get it via `MatrixUIView`; the macOS dev app uses an `NSView` host; the
`.saver` uses a `ScreenSaverView` host. All three host classes are <70
lines because the renderer does the work.

## Per-frame data flow

```
host (NSView / UIView / ScreenSaverView)
  ├─ displayLink / Timer tick ───→ renderer.tickOnce()
  │                                  └─ model.step()
  │                                  └─ update failure-box counters
  │
  └─ draw(_:) ───────────────────→ renderer.ensureSized(for: bounds)
                                       └─ if size changed: model.reset(w, h)
                                   renderer.render(in: ctx, bounds: bounds)
                                       └─ fill background
                                       └─ for each lit cell:
                                            ctx.draw(glyph, in: rect) × alpha
                                       └─ optionally draw failure box
```

`tickOnce()` and `render(in:)` are intentionally decoupled — the platform
hosts use different tick sources (`CADisplayLink` on UIKit, `Timer` on
macOS, `ScreenSaverView.animateOneFrame` in the .saver) but the model is
the same.

## `MatrixModel.step()` in detail

One tick does four things, in order:

1. **Fade all cells.** Each `cell.brightness *= fadeFactor` (0.92). Cells
   above `darkThreshold` may also have their `glyphIndex` rotated
   ("glyph churn", probability `glyphChurn` per cell).
2. **Advance every active drop.** Increment `tickCounter`; once it hits
   `ticksPerCell`, move `headRow` down by one. For each row in the trail,
   write a brightness curve into the corresponding cell (1.0 at the head,
   tapering with offset).
3. **Retire drops that have fully fallen off.**
4. **Probabilistically spawn a new drop in each unoccupied column.**
   Probability per column per tick: `spawnProbability` (0.02). Drops vary
   in `ticksPerCell` (1–3) and `trailLength` (6–18).

Constants are exposed as `public let` properties so tests can assert on
them without parsing magic numbers.

### Invariants worth knowing

- `cell.brightness` is clamped to `[0, 1]` through the lifecycle (tested
  by `MatrixModelTests.testStep_brightnessStaysInUnitRange`).
- At most one cell per column has `isHead = true` at any tick (tested by
  `MatrixModelTests.testStep_atMostOneHeadCellPerColumn`).
- After an encoding switch, every newly-written head glyph is sampled
  from the new encoding (tested by
  `MatrixModelTests.testEncodingSwitch_appliesToFutureSpawns`).
- The model is **not** thread-safe. All `step()` calls happen on the
  display link / timer thread; the renderer is single-threaded.

## `GlyphAtlas` — atlas loading and recoloring

`matrix1.png` is a 320×377 PNG bundled in `Sources/MatrixCore/Resources/`.
The atlas is 16 columns × 13 rows of 20×29 px glyphs (with the bottom row
slightly taller because 377 ÷ 13 isn't even).

### Index conventions

- `0–95` correspond to printable ASCII offset by 32. So `'0' → 16`,
  `'A' → 33`, `'Z' → 58`, space `→ 0`.
- `192–207` is the katakana row that gives the matrix rain its look.
- Per-mode encodings live as static constants
  (`matrixEncoding`, `dnaEncoding`, `binaryEncoding`, `hexEncoding`,
  `decimalEncoding`, `asciiEncoding`).

### The xmatrix recolor algorithm

The source PNG is green-on-black with white highlights at the head of the
glow. Each preset re-tints the atlas to the target color while preserving
the highlight. The algorithm (from xscreensaver's `xmatrix.c`):

```text
for each pixel (R, G, B):
    white  = min(R, B)                  # the white "core"
    colour = max(G - white, 0)          # the colored "halo"
    new R  = white + (colour * targetR) / 255
    new G  = white + (colour * targetG) / 255
    new B  = white + (colour * targetB) / 255
```

This runs once at atlas init; the recolored CGImages are cached for the
lifetime of the renderer. Changing color = constructing a new
`MatrixRenderer`.

## `MatrixRenderer.render(in:bounds:)`

```text
ctx.fill(bounds) with background           # always black for now
for row in 0..<gridHeight:
    for col in 0..<gridWidth:
        cell = cells[row * gridWidth + col]
        if cell.brightness <= darkThreshold: continue
        glyph = atlas.image(forGlyphIndex: cell.glyphIndex)
        x = col * glyphWidth
        y = bounds.height - (row + 1) * glyphHeight     # CG y-up
        ctx.setAlpha(cell.brightness)
        ctx.draw(glyph, in: rect)
```

The renderer assumes a **CG-default (y-up) context**. NSView delivers
this natively; UIKit pre-flips, so `MatrixUIView.draw(_:)` applies a
`translate + scale(-1)` CTM before calling `render` — see
[`platform-gotchas.md`](platform-gotchas.md).

## SYSTEM FAILURE overlay

Optional, off by default. Two timers in the renderer:

- `boxIntervalTicks` (default 400) — when hidden, the box appears.
- `boxVisibleTicks` (default 72) — when visible, the box disappears.

Both are tuned for the renderer's default 18 fps tick, i.e. ~22s
hidden / 4s visible.

The box is centered, sized to fit `"SYSTEM FAILURE"` in the active glyph
size, and drawn with a 5-stop palette (`GlyphAtlas.boxPalette(target:)`)
that's mirror-symmetric (dark → mid → bright → mid → dark) and derived
from the same target color the atlas is tinted with. The text is the
literal ASCII glyphs from the atlas — atlas indices for "SYSTEM FAILURE"
are pinned in `GlyphAtlasTests.testAtlasIndices_systemFailure` so a
silent renumbering would fail loudly.

## Bounds resize and `ensureSized`

When the host view's bounds change (window resize, device rotation,
first layout pass after init), `ensureSized(for:)` recomputes
`cols / rows` and calls `model.reset(...)`. This drops any in-flight
drops — acceptable because the only times this fires are:

- Initial layout, when the model was empty anyway.
- Window resize, which is rare for the saver and the dev app.
- Device rotation on iOS/iPad, which is rare during the rain.

If we ever wanted "carry drops across resize," `reset` would have to
remap surviving drops into the new grid. We've explicitly decided not to
because the visual jolt is preferable to building that mapping logic.

## Where to read next

- For the actual `step()` source, see
  [`../Sources/MatrixCore/MatrixModel.swift`](../Sources/MatrixCore/MatrixModel.swift).
- For the recolor implementation, see
  [`../Sources/MatrixCore/GlyphAtlas.swift`](../Sources/MatrixCore/GlyphAtlas.swift).
- For test coverage of all of the above, see
  [`testing.md`](testing.md).
