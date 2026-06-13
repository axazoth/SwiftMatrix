//
//  AppDelegate.swift
//  SwiftMatrix (macOS app)
//
//  Originally created as "Gaucho Life" by Mike Piatek-Jimenez on 9/10/18.
//  Copyright © 2018 Gaucho Software, LLC. (BSD 3-Clause)
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//
//  Redistribution and use in source and binary forms, with or without modification,
//  are permitted provided that the following conditions are met:
//
//  1. Redistributions of source code must retain the above copyright notice, this
//     list of conditions and the following disclaimer.
//
//  2. Redistributions in binary form must reproduce the above copyright notice, this
//     list of conditions and the following disclaimer in the documentation and/or
//     other materials provided with the distribution.
//
//  3. Neither the name of the copyright holder nor the names of its contributors
//     may be used to endorse or promote products derived from this software without
//     specific prior written permission.
//
//  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
//  ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
//  WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED.
//  IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT,
//  INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING,
//  BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
//  DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF
//  LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE
//  OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED
//  OF THE POSSIBILITY OF SUCH DAMAGE.
//

import Cocoa
import MatrixCore

@NSApplicationMain
class AppDelegate: NSObject, NSApplicationDelegate {

    private var creditsWindowController: CreditsWindowController?
    private var settingsWindowController: MatrixSettingsWindowController?
    private var menuBarStatusItem: NSStatusItem?
    /// Last applied activation policy, so `applyHostSettings(_:)` can
    /// detect a real Dock ↔ menu-bar transition and bring the rain window
    /// forward (so the user doesn't lose it when switching to .accessory).
    private var currentActivationPolicy: NSApplication.ActivationPolicy = .regular

    func applicationDidFinishLaunching(_ aNotification: Notification) {
        // Order matters: strip the unwanted top-level menus first so the
        // Acknowledgements item lands in the right place (the app menu,
        // not the removed Help menu).
        removeUnwantedMainMenus()
        installAcknowledgementsMenuItem()
        installSaverMenuItem()
        installMinimizeToMenuBarMenuItem()
        wireSettingsMenuItem()

        // Apply persisted host-level settings (Dock vs menu-bar) and
        // listen for live changes from the Settings window.
        currentActivationPolicy = NSApp.activationPolicy()
        applyHostSettings(MacOSSettings.load())
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(settingsDidChange(_:)),
            name: .matrixSettingsDidChange,
            object: nil)
    }

    func applicationWillTerminate(_ aNotification: Notification) {
        // Explicitly remove the status item — macOS won't always reap a
        // stranded NSStatusItem on process exit, leaving a ghost glyph in
        // the menu bar until the next reboot or SystemUIServer restart.
        removeMenuBarIcon()
    }

    /// In Dock (`.regular`) mode SwiftMatrix is a single-window utility, so
    /// closing the rain window should quit. Without this, AppKit's default
    /// (return `false`) strands a windowless process in the Dock — and in
    /// Dock mode there is no recovery path, because the "Bring to Front"
    /// item lives only on the menu-bar status item, which exists only in
    /// `.accessory` mode. In menu-bar (`.accessory`) mode the app is meant
    /// to persist in the background, so a window close must NOT terminate
    /// it (recovery there is the status item). Hide paths (`NSApp.hide` /
    /// accessory `orderOut`) don't *close* the window, so they don't trip
    /// this. When an auxiliary window (Settings/Credits) is also open,
    /// closing the rain isn't the last close, so the app stays up as
    /// expected.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return NSApp.activationPolicy() == .regular
    }

    /// Reopen (Dock-icon click, or relaunch while already running) with no
    /// visible windows: bring the rain window back rather than sitting idle
    /// as a windowless process. Belt-and-suspenders alongside the quit-on-
    /// last-close above — covers the hidden-then-reopen case.
    func applicationShouldHandleReopen(_ sender: NSApplication,
                                       hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            bringRainWindowForward()
        }
        return true
    }

    // MARK: - macOS host-level settings (dock icon, menu bar icon)

    @objc private func settingsDidChange(_ note: Notification) {
        guard let model = note.object as? MatrixSettingsModel else { return }
        applyHostSettings(model)
    }

    /// Pushes `hostPresence` into NSApp + NSStatusBar. Idempotent — called
    /// on launch and on every settings commit. When the activation policy
    /// actually changes (Dock ↔ menu-bar), forces the rain window forward
    /// so the user doesn't lose it: switching to `.accessory` drops the
    /// app off the Dock and out of ⌘-Tab, and macOS otherwise lets it
    /// drift behind whatever was last frontmost.
    private func applyHostSettings(_ model: MatrixSettingsModel) {
        let targetPolicy: NSApplication.ActivationPolicy
        switch model.hostPresence {
        case .dock:    targetPolicy = .regular
        case .menuBar: targetPolicy = .accessory
        }
        let policyChanged = (targetPolicy != currentActivationPolicy)
        NSApp.setActivationPolicy(targetPolicy)
        currentActivationPolicy = targetPolicy

        switch model.hostPresence {
        case .dock:    removeMenuBarIcon()
        case .menuBar: installMenuBarIcon()
        }

        if policyChanged {
            bringRainWindowForward()
        }
    }

    /// Installs an NSStatusItem with a dropdown that mirrors the app menu.
    /// Called when host presence is `.menuBar` — without this, the user
    /// would have no quick access to Settings / Quit in accessory mode.
    /// Idempotent.
    private func installMenuBarIcon() {
        guard menuBarStatusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = AppDelegate.makeMenuBarIcon()
        item.button?.image?.isTemplate = true
        item.button?.toolTip = "SwiftMatrix"

        let menu = NSMenu()
        // Bring to Front is the recovery path when the rain window has been
        // lost behind other apps (especially likely while in accessory
        // activation mode where there's no Dock icon to click).
        menu.addItem(menuItem(title: "Bring to Front",
                              action: #selector(bringToFront(_:)),
                              keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(menuItem(title: "Settings…",
                              action: #selector(showSettings(_:)),
                              keyEquivalent: ","))
        menu.addItem(menuItem(title: "Install Screen Saver…",
                              action: #selector(installScreenSaver(_:)),
                              keyEquivalent: ""))
        menu.addItem(menuItem(title: "Acknowledgements…",
                              action: #selector(showAcknowledgements(_:)),
                              keyEquivalent: ""))
        menu.addItem(.separator())
        // Custom Hide instead of `NSApplication.hide(_:)` so it works in
        // accessory mode (where the system disables the standard hide
        // selector). Recovery is the "Bring to Front" item above.
        menu.addItem(menuItem(title: "Hide SwiftMatrix",
                              action: #selector(hideSwiftMatrix(_:)),
                              keyEquivalent: "h"))
        let quitItem = NSMenuItem(title: "Quit SwiftMatrix",
                                  action: #selector(NSApplication.terminate(_:)),
                                  keyEquivalent: "q")
        menu.addItem(quitItem)
        item.menu = menu
        menuBarStatusItem = item
    }

    private func removeMenuBarIcon() {
        if let item = menuBarStatusItem {
            NSStatusBar.system.removeStatusItem(item)
        }
        menuBarStatusItem = nil
    }

    private func menuItem(title: String, action: Selector, keyEquivalent: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        item.target = self
        return item
    }

    /// Renders the katakana ヌ glyph horizontally mirrored (the "Matrix"
    /// look — every kana in the iconic rain is a left/right-flipped
    /// half-width katakana). Drawn with the system font so it stays
    /// crisp at the small sizes NSStatusBar uses; flipped via a CTM
    /// scale-x by -1 around the image's vertical center.
    private static func makeMenuBarIcon() -> NSImage {
        // 18pt matches the standard NSStatusItem icon box. The renderer
        // is resolution-independent — AppKit invokes the drawing
        // handler again at @2x for Retina.
        let target = NSSize(width: 18, height: 18)
        let font = NSFont.systemFont(ofSize: 15, weight: .bold)
        let glyph = "ヌ" as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.black,
        ]
        let textSize = glyph.size(withAttributes: attrs)
        return NSImage(size: target, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.saveGState()
            // Horizontal flip around the rect's vertical center.
            ctx.translateBy(x: rect.width, y: 0)
            ctx.scaleBy(x: -1, y: 1)
            let drawOrigin = CGPoint(
                x: (rect.width  - textSize.width)  / 2,
                y: (rect.height - textSize.height) / 2)
            glyph.draw(at: drawOrigin, withAttributes: attrs)
            ctx.restoreGState()
            return true
        }
    }

    /// Strips the storyboard-supplied File / Edit / Format / View / Window /
    /// Help menus from the main menu bar. SwiftMatrix is a single-window
    /// renderer; none of those menus host commands we ship. The app menu
    /// (with Settings…, Install Screen Saver…, Acknowledgements…, Quit)
    /// stays.
    private func removeUnwantedMainMenus() {
        guard let mainMenu = NSApp.mainMenu else { return }
        let unwanted: Set<String> = ["File", "Edit", "Format", "View", "Window", "Help"]
        // Walk a copy so we can remove safely.
        for item in mainMenu.items where unwanted.contains(item.title)
                                       || unwanted.contains(item.submenu?.title ?? "") {
            mainMenu.removeItem(item)
        }
    }

    /// Injects an "Acknowledgements…" item into the app menu, immediately
    /// below the system "About SwiftMatrix" item that the storyboard
    /// provides. Lives in the app menu (not Help) because the Help menu is
    /// stripped by `removeUnwantedMainMenus()`.
    private func installAcknowledgementsMenuItem() {
        guard let appMenu = NSApp.mainMenu?.items.first?.submenu else { return }
        let item = NSMenuItem(title: "Acknowledgements…",
                              action: #selector(showAcknowledgements(_:)),
                              keyEquivalent: "")
        item.target = self
        // Insert just below the "About SwiftMatrix" item when present;
        // otherwise put it at the top of the app menu.
        let aboutIdx = appMenu.items.firstIndex(where: { $0.title.hasPrefix("About") }) ?? -1
        appMenu.insertItem(item, at: aboutIdx + 1)
    }

    /// The storyboard ships a "Preferences…" item under the app menu with
    /// `⌘,` already wired but no action. Rename it to the macOS-13+ "Settings…"
    /// convention and route it at `showSettings(_:)`.
    private func wireSettingsMenuItem() {
        guard let appMenu = NSApp.mainMenu?.items.first?.submenu else { return }
        guard let item = appMenu.items.first(where: {
            $0.title == "Preferences…" || $0.title == "Settings…"
        }) else { return }
        item.title = "Settings…"
        item.target = self
        item.action = #selector(showSettings(_:))
    }

    /// Adds a "Minimize to Menu Bar" item to the app menu just below
    /// "Install Screen Saver…". Reachable while the Dock icon is still
    /// present — once the user minimizes, the dropdown is the menu-bar
    /// status item itself, which has its own duplicate of this action.
    private func installMinimizeToMenuBarMenuItem() {
        guard let appMenu = NSApp.mainMenu?.items.first?.submenu else { return }
        let item = NSMenuItem(title: "Minimize to Menu Bar",
                              action: #selector(minimizeToMenuBar(_:)),
                              keyEquivalent: "")
        item.target = self
        let anchorIdx = appMenu.items.firstIndex(where: { $0.title == "Install Screen Saver…" })
            ?? appMenu.items.firstIndex(where: { $0.title == "Settings…" })
            ?? -1
        appMenu.insertItem(item, at: anchorIdx + 1)
    }

    /// Adds an "Install Screen Saver…" item to the app menu, just below the
    /// Settings… item we wired up above.
    private func installSaverMenuItem() {
        guard let appMenu = NSApp.mainMenu?.items.first?.submenu else { return }
        let item = NSMenuItem(title: "Install Screen Saver…",
                              action: #selector(installScreenSaver(_:)),
                              keyEquivalent: "")
        item.target = self
        // Insert after "Settings…" / "Preferences…" if present, otherwise at top.
        let anchorIdx = appMenu.items.firstIndex(where: {
            $0.title == "Settings…" || $0.title == "Preferences…"
        }) ?? -1
        appMenu.insertItem(item, at: anchorIdx + 1)
    }

    @objc func showAcknowledgements(_ sender: Any?) {
        if creditsWindowController == nil {
            creditsWindowController = CreditsWindowController()
        }
        creditsWindowController?.present()
    }

    @objc func showSettings(_ sender: Any?) {
        // If a settings window is already on-screen, just bring it forward.
        // Without this, invoking Settings… from the app menu, the
        // right-click rain menu, and the menu-bar status item all
        // independently stack new windows.
        if let existing = settingsWindowController?.window, existing.isVisible {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        // Renderer-tuning sliders (Spawn Density / Fade Factor / FPS) are a
        // real, shipped setting now — shown in every build of both the dev
        // app and the saver's configure sheet.
        let showDebugKnobs = true

        // Recreate per fresh show so the window always reflects current
        // persisted state (the user may have edited defaults from elsewhere
        // between window closures).
        let controller = MatrixSettingsWindowController(
            settings: MacOSSettings.load(),
            onCommit: { updated in
                updated.save()
                NotificationCenter.default.post(name: .matrixSettingsDidChange,
                                                object: updated)
            },
            onInstallSaver: { [weak self] in
                self?.runSaverInstall(over: self?.settingsWindowController?.window)
            },
            showDebugKnobs: showDebugKnobs)
        settingsWindowController = controller
        controller.window?.center()
        controller.showWindow(nil)
        controller.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func installScreenSaver(_ sender: Any?) {
        runSaverInstall(over: NSApp.mainWindow)
    }

    /// Forces the rain window forward even in accessory mode (where there
    /// is no Dock icon to click). Wired into both the menu-bar status
    /// item's "Bring to Front" item and `applyHostSettings(_:)` when the
    /// activation policy changes.
    @objc func bringToFront(_ sender: Any?) {
        bringRainWindowForward()
    }

    /// Hides the rain window. Routed through a custom action (rather than
    /// `NSApplication.hide(_:)`) because the system disables the standard
    /// hide selector in `.accessory` mode — leaving the right-click /
    /// status-item Hide items greyed out exactly when they're needed most.
    /// In regular (Dock) mode we still defer to `NSApp.hide(_:)` so the
    /// Dock icon shows the system "hidden" state and click-to-unhide
    /// works as expected. In accessory mode we `orderOut` the windows;
    /// the menu-bar status item's "Bring to Front" item is the recovery
    /// path.
    @objc func hideSwiftMatrix(_ sender: Any?) {
        if NSApp.activationPolicy() == .accessory {
            for window in NSApp.windows where window.canBecomeMain {
                window.orderOut(nil)
            }
        } else {
            NSApp.hide(nil)
        }
    }

    /// Convenience action: flip the persisted host presence to `.menuBar`
    /// and apply it live. Wired from the app menu's "Minimize to Menu Bar"
    /// item and from the rain window's right-click context menu. No-op
    /// when already in menu-bar mode.
    @objc func minimizeToMenuBar(_ sender: Any?) {
        var settings = MacOSSettings.load()
        guard settings.hostPresence != .menuBar else { return }
        settings.hostPresence = .menuBar
        settings.save()
        NotificationCenter.default.post(name: .matrixSettingsDidChange,
                                        object: settings)
    }

    /// Shared bring-forward path used by `bringToFront(_:)` and by the
    /// auto-recover on activation-policy change. `orderFrontRegardless()`
    /// is the accessory-app-friendly equivalent of activate-and-front —
    /// `makeKeyAndOrderFront` alone is not enough when the app has no
    /// Dock icon to be activated through.
    private func bringRainWindowForward() {
        NSApp.unhide(nil)
        NSApp.activate(ignoringOtherApps: true)
        for window in NSApp.windows where window.canBecomeMain {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.orderFrontRegardless()
        }
        NSApp.windows.first(where: { $0.canBecomeMain })?.makeKeyAndOrderFront(nil)
    }

    /// Single funnel so the menu-item path and the Settings-window button
    /// path share identical install behavior.
    private func runSaverInstall(over parent: NSWindow?) {
        SaverInstaller.install(over: parent)
    }
}
