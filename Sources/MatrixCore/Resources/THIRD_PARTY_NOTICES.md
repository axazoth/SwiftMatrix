# Third-Party Notices

SwiftMatrix is Copyright © 2026 Steven Berstler <axazoth@gmail.com>, and is
distributed under the BSD 3-Clause License (see `LICENSE` at the repository
root).

SwiftMatrix incorporates code and assets from the following third-party projects.
Their original license notices are reproduced below.

---

## 1. Gaucho Life

The Swift project structure, `AppDelegate.swift`, and several scaffolding files
in this repository originated in the Gaucho Life project by Mike Piatek-Jimenez
(Gaucho Software, LLC), and are redistributed under the BSD 3-Clause License.

```
BSD 3-Clause License

Copyright (c) 2020, Gaucho Software, LLC.
All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice, this
   list of conditions and the following disclaimer.

2. Redistributions in binary form must reproduce the above copyright notice,
   this list of conditions and the following disclaimer in the documentation
   and/or other materials provided with the distribution.

3. Neither the name of the copyright holder nor the names of its
   contributors may be used to endorse or promote products derived from
   this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

---

## 2. xscreensaver — `xmatrix.c`

The glyph-atlas indexing and recoloring logic in `Sources/MatrixCore/GlyphAtlas.swift`
is adapted from `xmatrix.c` in xscreensaver by Jamie Zawinski. The copyright
line below is reproduced verbatim from the upstream source at
`hacks/xmatrix.c` (Zygo/xscreensaver read-only GitHub mirror, master, retrieved
2026-05-15; re-verified 2026-05-16 against a local xscreensaver checkout —
year range matches the upstream header exactly). xscreensaver is distributed
under the following permissive (MIT-style) license:

```
xscreensaver, Copyright (c) 1999-2018 Jamie Zawinski <jwz@jwz.org>

Permission to use, copy, modify, distribute, and sell this software and its
documentation for any purpose is hereby granted without fee, provided that
the above copyright notice appear in all copies and that both that
copyright notice and this permission notice appear in supporting
documentation.  No representations are made about the suitability of this
software for any purpose.  It is provided "as is" without express or
implied warranty.
```

---

## 3. `Sources/MatrixCore/Resources/matrix1.png`

The bitmap glyph sheet `matrix1.png` (a 16-column × 13-row grid of katakana
and digit glyphs) is the glyph atlas distributed with xscreensaver under
`hacks/images/matrix1.png` and is covered by the same xscreensaver license
reproduced in section 2 above.
