//
//  SaverInstaller.swift
//  SwiftMatrix (macOS app)
//
//  Copies the bundled SwiftMatrix.saver from this app's Resources/ into
//  the user's screen savers folder, then optionally jumps the user to
//  System Settings → Wallpaper for activation.
//
//  Why NSSavePanel: a sandboxed Mac App Store app cannot write to
//  ~/Library/Screen Savers/ directly (the sandbox redirects ~/Library to
//  the container). NSSavePanel + Powerbox grants the app a one-shot
//  write extension at whatever path the user picks, which is the
//  MAS-compliant pattern. Pre-pointing the panel at ~/Library/Screen Savers/
//  and pre-filling the filename means the user typically just clicks Save.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import Cocoa

enum SaverInstaller {

    /// Bundle name (without extension) of the embedded saver.
    private static let saverName = "SwiftMatrix"

    /// Presents the install flow as a sheet attached to `parent` if non-nil,
    /// or modal otherwise. Errors surface as alerts; the user is offered
    /// System Settings → Wallpaper after a successful install.
    static func install(over parent: NSWindow? = nil) {
        guard let bundled = Bundle.main.url(forResource: saverName, withExtension: "saver") else {
            presentError(over: parent,
                         message: "Screen saver bundle missing from this build.",
                         info: "Re-build the SwiftMatrix scheme — the post-build script embeds SwiftMatrix.saver into the app's Resources folder.")
            return
        }

        let panel = NSSavePanel()
        panel.title = "Install SwiftMatrix Screen Saver"
        panel.message = "Choose where to install. The default location is ~/Library/Screen Savers/, which is where macOS looks for screen savers."
        panel.prompt = "Install"
        panel.nameFieldStringValue = "\(saverName).saver"
        panel.directoryURL = userScreenSaversFolder()
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.showsHiddenFiles = true   // ~/Library is hidden by default

        let handler: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, let dest = panel.url else { return }
            do {
                try copyBundle(from: bundled, to: dest)
                offerToOpenScreenSaverSettings(over: parent)
            } catch {
                presentError(over: parent,
                             message: "Couldn't install the screen saver.",
                             info: error.localizedDescription)
            }
        }

        if let parent {
            panel.beginSheetModal(for: parent, completionHandler: handler)
        } else {
            handler(panel.runModal())
        }
    }

    // MARK: - Helpers

    /// Stages a copy of the bundle in the app's temporary directory, then
    /// swaps it into place with `replaceItemAt`. Unlike a remove-then-copy,
    /// a previously installed saver is never deleted until its replacement
    /// is fully staged — a failed copy (disk full, revoked extension) leaves
    /// the existing install untouched. The Powerbox write extension from the
    /// NSSavePanel covers `dest`; the staging copy lives in our own sandbox.
    private static func copyBundle(from src: URL, to dest: URL) throws {
        let fm = FileManager.default
        let stagingDir = fm.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: stagingDir) }
        let staged = stagingDir.appendingPathComponent(dest.lastPathComponent)
        try fm.copyItem(at: src, to: staged)
        if fm.fileExists(atPath: dest.path) {
            _ = try fm.replaceItemAt(dest, withItemAt: staged)
        } else {
            try fm.moveItem(at: staged, to: dest)
        }
    }

    /// Real `~/Library/Screen Savers/` — *not* the sandbox container's
    /// equivalent. `FileManager.urls(for: .libraryDirectory, in: .userDomainMask)`
    /// returns the container's library under sandbox; we need the user's
    /// actual home directory so the NSSavePanel opens where macOS will
    /// actually look for screen savers. `NSHomeDirectoryForUser(NSUserName())`
    /// bypasses the sandbox redirection.
    private static func userScreenSaversFolder() -> URL? {
        guard let realHome = NSHomeDirectoryForUser(NSUserName()) else {
            return nil
        }
        return URL(fileURLWithPath: realHome, isDirectory: true)
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Screen Savers", isDirectory: true)
    }

    private static func offerToOpenScreenSaverSettings(over parent: NSWindow?) {
        let alert = NSAlert()
        alert.messageText = "Screen Saver Installed"
        alert.informativeText = "Open System Settings → Wallpaper to activate SwiftMatrix?"
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Not Now")
        alert.alertStyle = .informational

        let respond: (NSApplication.ModalResponse) -> Void = { response in
            if response == .alertFirstButtonReturn {
                openScreenSaverSettings()
            }
        }
        if let parent {
            alert.beginSheetModal(for: parent, completionHandler: respond)
        } else {
            respond(alert.runModal())
        }
    }

    /// Opens the macOS System Settings (or System Preferences on macOS 12) to
    /// the screen-saver pane. The URL scheme changed between macOS versions;
    /// we try the modern one first and fall back to the legacy one.
    private static func openScreenSaverSettings() {
        let urls = [
            // macOS 14+
            "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension",
            // macOS 13
            "x-apple.systempreferences:com.apple.ScreenSaver-Settings.extension",
            // macOS 12 and earlier
            "x-apple.systempreferences:com.apple.preference.desktopscreeneffect",
        ]
        for raw in urls {
            if let url = URL(string: raw), NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    private static func presentError(over parent: NSWindow?, message: String, info: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = info
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        if let parent {
            alert.beginSheetModal(for: parent, completionHandler: { _ in })
        } else {
            alert.runModal()
        }
    }
}
