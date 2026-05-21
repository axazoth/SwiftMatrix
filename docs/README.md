# `docs/`

Material aimed at a contributor (human or AI) ready to dig into a specific
subsystem. The repo-root markdown files are the high-level entry points;
everything here goes one level down.

## Index

| Page | What you'll find |
|------|------------------|
| [`rendering-pipeline.md`](rendering-pipeline.md) | How `MatrixCore` turns a tick into pixels — `MatrixModel` state, `GlyphAtlas` recoloring, `MatrixRenderer` draw loop, failure-box state machine. |
| [`settings-and-persistence.md`](settings-and-persistence.md) | `MatrixSettingsModel`, the unified `customColor` override, and the three different storage primitives behind it. |
| [`testing.md`](testing.md) | Test suite layout, conventions, how to extend, and which kinds of bugs the existing coverage will / won't catch. |
| [`platform-gotchas.md`](platform-gotchas.md) | Concrete platform-specific traps SwiftMatrix has hit (Carbon `RGBColor`, UIKit y-flip, missing scene manifest, `UISlider` absence on tvOS, etc.) and the patterns we use to dodge them. |

## Repo-root docs (the entry points)

These live at the repo root because they answer the first questions a new
reader asks:

| Question | Doc |
|----------|-----|
| What is this project, how do I build it? | [`../README.md`](../README.md) |
| Why is the code organized this way? | [`../ARCHITECTURE.md`](../ARCHITECTURE.md) |
| Who owns which third-party code? | [`../THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md) |

## When to add a page here

Add a page to `docs/` when:

- The material is more than a paragraph or two but isn't a top-of-mind
  entry-point question (so it shouldn't be at the root).
- It explains *how* a subsystem works internally, rather than *why* the
  architecture is shaped the way it is (the latter belongs in
  `ARCHITECTURE.md`).
