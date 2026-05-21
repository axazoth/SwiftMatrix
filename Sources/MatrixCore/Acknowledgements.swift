//
//  Acknowledgements.swift
//  MatrixCore
//
//  Loads the bundled THIRD_PARTY_NOTICES.md so every app target can display
//  the same attribution text from a single source. The .md at the repo root
//  is the developer-facing source of truth; this copy is what users see.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import Foundation

/// Exposes the bundled third-party attribution text so each app's
/// Acknowledgements / Credits surface displays an identical copy.
public enum Acknowledgements {
    /// Contents of the bundled `THIRD_PARTY_NOTICES.md`. If the resource is
    /// missing (e.g. consumed from a build that lost `Resources/`), returns
    /// a short fallback pointing at the in-repo file.
    public static var text: String {
        guard let url = Bundle.module.url(forResource: "THIRD_PARTY_NOTICES",
                                          withExtension: "md"),
              let str = try? String(contentsOf: url, encoding: .utf8) else {
            return "Third-party notices unavailable. "
                + "See THIRD_PARTY_NOTICES.md in the repository."
        }
        return str
    }
}
