# SwiftMatrix

A multi-platform Matrix-rain renderer.

| Target              | Platform        | Form            |
|---------------------|-----------------|-----------------|
| `SwiftMatrix`       | macOS 12+       | App             |
| `SwiftMatrixSaver`  | macOS 12+       | `.saver` bundle |
| `SwiftMatrix-iOS`   | iOS / iPadOS 15+| Universal app   |
| `SwiftMatrix-tvOS`  | tvOS 15+        | App             |

All four targets share `MatrixCore` — a local Swift Package containing the
platform-neutral rendering pipeline (model, glyph atlas, renderer).

## Layout

```
.
├── Package.swift                  # MatrixCore package manifest
├── project.yml                    # XcodeGen spec — generates SwiftMatrix.xcodeproj
├── Sources/MatrixCore/            # Shared rendering pipeline (Foundation + CoreGraphics only)
│   └── Resources/matrix1.png
├── Tests/MatrixCoreTests/         # `swift test`
├── Apps/
│   ├── macOS/                     # AppKit dev app target
│   ├── macOSSaver/                # ScreenSaverView .saver bundle target
│   ├── macOSShared/               # NSColor↔RGBColor bridging
│   ├── iOS/                       # iOS + iPadOS app target
│   ├── tvOS/                      # tvOS app target
│   └── UIKitShared/               # UIColor bridging + MatrixUIView (iOS + tvOS)
├── LICENSE                        # BSD 3-Clause (inherited from upstream)
├── THIRD_PARTY_NOTICES.md         # Upstream license attributions
└── ARCHITECTURE.md                # Design rationale (layering, coord systems, gotchas)
```

## Documentation map

| If you want to know… | Read… |
|---|---|
| What this is and how to build it | This file (`README.md`) |
| Why the code is organized this way | [`ARCHITECTURE.md`](ARCHITECTURE.md) |
| Who owns which third-party code | [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) |

## Building

### Run the MatrixCore tests

```sh
swift test
```

### Generate the Xcode project

```sh
brew install xcodegen          # one-time
xcodegen generate              # produces SwiftMatrix.xcodeproj
open SwiftMatrix.xcodeproj
```

The `.xcodeproj` is gitignored — re-run `xcodegen generate` after any change
to `project.yml`, the file layout under `Apps/`, or `Package.swift`. The four
schemes (`SwiftMatrix`, `SwiftMatrixSaver`, `SwiftMatrix-iOS`,
`SwiftMatrix-tvOS`) are then runnable from Xcode.

### Install the screen saver

After building the `SwiftMatrixSaver` target, double-click the resulting
`.saver` bundle in `~/Library/Developer/Xcode/DerivedData/` (or wherever your
DerivedData lives) — System Settings → Screen Saver will prompt to install it.

## Attribution

SwiftMatrix is a derivative work that builds on two prior projects:

- **Gaucho Life** by Mike Piatek-Jimenez (Gaucho Software, LLC) — provides
  the Swift project scaffolding and is licensed under the BSD 3-Clause License.
- **xscreensaver — `xmatrix.c`** by Jamie Zawinski — the glyph-atlas indexing
  and recoloring logic in `Sources/MatrixCore/GlyphAtlas.swift` is adapted
  from `xmatrix.c`, and `Sources/MatrixCore/Resources/matrix1.png` is the
  glyph sheet distributed with it. Both are used under xscreensaver's
  permissive (MIT-style) license.

Per BSD 3-Clause clause 3, neither Gaucho Software, LLC nor Mike
Piatek-Jimenez endorses or promotes this fork.

## License

SwiftMatrix is distributed under the BSD 3-Clause License — see [`LICENSE`](LICENSE).

Third-party license notices for the upstream projects above are reproduced
in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md). Both files must
accompany any redistribution of this project.
