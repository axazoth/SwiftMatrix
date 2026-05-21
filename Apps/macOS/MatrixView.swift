//
//  MatrixView.swift
//  SwiftMatrix (macOS app)
//
//  Dev-app NSView that hosts the MatrixCore render pipeline so the look can
//  be iterated without installing as a .saver. The view loads its initial
//  settings from MacOSSettings (UserDefaults.standard) and listens for
//  .matrixSettingsDidChange so the Settings… window can live-swap the
//  renderer without restarting the app.
//
//  Originally derived from Gaucho Life by Mike Piatek-Jimenez (BSD 3-Clause).
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//  See LICENSE and THIRD_PARTY_NOTICES.md at the repository root.
//

import Cocoa
import MatrixCore

class MatrixView: NSView {
    private var settings = MacOSSettings.load()
    private var renderer: MatrixRenderer

    override init(frame frameRect: NSRect) {
        self.renderer = MatrixView.makeRenderer(from: settings)
        super.init(frame: frameRect)
    }

    required init?(coder: NSCoder) {
        self.renderer = MatrixView.makeRenderer(from: settings)
        super.init(coder: coder)
    }

    /// The view is opaque only when the renderer's background fill is fully
    /// opaque. Otherwise we composite through to whatever's behind the
    /// window (so the user-selected translucency actually shows).
    override var isOpaque: Bool { settings.backgroundOpacity >= 1.0 }

    override func draw(_ dirtyRect: NSRect) {
        renderer.ensureSized(for: bounds)
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        // The renderer's first action is to fill `bounds` with `background`.
        // When background is translucent and the view/window are also
        // transparent, AppKit needs the dirty rect cleared first so the
        // previous frame's pixels don't accumulate.
        if !isOpaque {
            ctx.clear(bounds)
        }
        renderer.render(in: ctx, bounds: bounds)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window = window {
            // Always drag-by-background: combined with our `mouseDown`
            // override, this means any click on the rain (left or
            // background) moves the window — unless the user has chosen
            // "Pin Position", which `togglePinPosition` enforces.
            window.isMovable = !isPositionPinned
            window.isMovableByWindowBackground = !isPositionPinned
            applyWindowLevel()
            // Permanent transparent title bar: rain extends edge-to-edge,
            // title text is suppressed, traffic lights fade in on hover
            // (`updateTrafficLightsVisibility`). This replaces the older
            // "Hide Title Bar" right-click toggle.
            window.styleMask.insert(.fullSizeContentView)
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            setTrafficLightsVisible(false, animated: false)
            applyMinimizeButtonState()
            applyWindowTransparency()
            renderer.startTicking { [weak self] in self?.setNeedsDisplay(self?.bounds ?? .zero) }
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(settingsDidChange(_:)),
                name: .matrixSettingsDidChange,
                object: nil)
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(debugKnobsDidChange(_:)),
                name: .devDebugSettingsDidChange,
                object: nil)
        } else {
            renderer.stop()
            NotificationCenter.default.removeObserver(self, name: .matrixSettingsDidChange, object: nil)
            NotificationCenter.default.removeObserver(self, name: .devDebugSettingsDidChange, object: nil)
        }
    }

    // MARK: - Hover-to-reveal traffic lights

    /// `inVisibleRect` keeps the tracking area in sync with view resizes
    /// without us having to recompute the rect manually. `activeAlways`
    /// fires even when the window isn't key — important because the user
    /// may need to click the traffic lights to bring the window forward
    /// from another app.
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self {
            removeTrackingArea(area)
        }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil)
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) {
        setTrafficLightsVisible(true, animated: true)
    }

    override func mouseExited(with event: NSEvent) {
        setTrafficLightsVisible(false, animated: true)
    }

    /// Fades the three standard window buttons in/out together. Targets
    /// `alphaValue` (not `isHidden`) so the layout doesn't jump and so
    /// the fade animates smoothly via `NSAnimationContext`.
    private func setTrafficLightsVisible(_ visible: Bool, animated: Bool) {
        guard let window = window else { return }
        let buttons: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
        let targetAlpha: CGFloat = visible ? 1.0 : 0.0
        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.15
                for type in buttons {
                    window.standardWindowButton(type)?.animator().alphaValue = targetAlpha
                }
            }
        } else {
            for type in buttons {
                window.standardWindowButton(type)?.alphaValue = targetAlpha
            }
        }
    }

    @objc private func settingsDidChange(_ note: Notification) {
        guard let updated = note.object as? MatrixSettingsModel else { return }
        settings = updated
        renderer.stop()
        renderer = MatrixView.makeRenderer(from: updated)
        renderer.startTicking { [weak self] in self?.setNeedsDisplay(self?.bounds ?? .zero) }
        applyWindowTransparency()
        applyMinimizeButtonState()
        setNeedsDisplay(bounds)
    }

    @objc private func debugKnobsDidChange(_ note: Notification) {
        guard let updated = note.object as? DevDebugSettings else { return }
        let fpsChanged = renderer.fps != updated.fps
        renderer.spawnProbability  = updated.spawnProbability
        renderer.fadeFactor        = updated.fadeFactor
        renderer.glyphChurn        = updated.glyphChurn
        renderer.fps               = updated.fps
        renderer.boxIntervalTicks  = updated.boxIntervalTicks
        renderer.boxVisibleTicks   = updated.boxVisibleTicks
        // Foundation Timer captures its interval at scheduling time, so an
        // fps change has no effect until the timer is restarted.
        if fpsChanged, window != nil {
            renderer.stop()
            renderer.startTicking { [weak self] in self?.setNeedsDisplay(self?.bounds ?? .zero) }
        }
    }

    /// Pushes the current opacity state to the host window. When opacity is
    /// `1.0`, the window is opaque (the normal macOS look); when `< 1.0`,
    /// the window is made transparent so the renderer's translucent
    /// background composites through to the desktop.
    private func applyWindowTransparency() {
        guard let window = window else { return }
        if settings.backgroundOpacity >= 1.0 {
            window.isOpaque = true
            window.backgroundColor = .windowBackgroundColor
            window.hasShadow = true
        } else {
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
        }
    }

    // MARK: - Right-click context menu + window controls

    /// Transient session state for the window-behavior toggles. These
    /// are deliberately not persisted to UserDefaults. The three z-order
    /// modes (`isFloatingOnTop`, `isStaysInBackground`, `isDesktopMode`)
    /// are mutually exclusive — turning one on clears the other two.
    /// Desktop Mode additionally pins opacity to 0 and snaps the window
    /// to `screen.frame`; `preDesktopModeOpacity` snapshots the user's
    /// previous opacity so toggling Desktop Mode off restores it.
    private var isFloatingOnTop = false
    private var isStaysInBackground = false
    private var isDesktopMode = false
    private var isPositionPinned = false
    private var preDesktopModeOpacity: Double?

    /// Always-on left-click-and-drag: clicking anywhere on the rain
    /// moves the window. Right-click is routed separately by AppKit and
    /// goes to `menu(for event:)`, so the context menu still works.
    override func mouseDown(with event: NSEvent) {
        if let window = window, window.isMovable {
            window.performDrag(with: event)
        } else {
            super.mouseDown(with: event)
        }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        let floatItem = NSMenuItem(
            title: "Float on Top",
            action: #selector(toggleFloatOnTop(_:)),
            keyEquivalent: "")
        floatItem.target = self
        floatItem.state = isFloatingOnTop ? .on : .off
        menu.addItem(floatItem)

        let backgroundItem = NSMenuItem(
            title: "Stays in Background",
            action: #selector(toggleStaysInBackground(_:)),
            keyEquivalent: "")
        backgroundItem.target = self
        backgroundItem.state = isStaysInBackground ? .on : .off
        menu.addItem(backgroundItem)

        let desktopItem = NSMenuItem(
            title: "Desktop Mode",
            action: #selector(toggleDesktopMode(_:)),
            keyEquivalent: "")
        desktopItem.target = self
        desktopItem.state = isDesktopMode ? .on : .off
        menu.addItem(desktopItem)

        let pinItem = NSMenuItem(
            title: "Pin Position",
            action: #selector(togglePinPosition(_:)),
            keyEquivalent: "")
        pinItem.target = self
        pinItem.state = isPositionPinned ? .on : .off
        menu.addItem(pinItem)

        menu.addItem(.separator())
        let settingsItem = NSMenuItem(
            title: "Settings…",
            action: #selector(AppDelegate.showSettings(_:)),
            keyEquivalent: ",")
        settingsItem.target = NSApp.delegate
        menu.addItem(settingsItem)
        // Routed through `AppDelegate.hideSwiftMatrix(_:)` (not the
        // standard `NSApplication.hide(_:)`) so it stays enabled in
        // accessory/menu-bar mode. In Dock mode the user re-shows via
        // the Dock icon; in menu-bar mode via the status item → Bring
        // to Front.
        let hideItem = NSMenuItem(
            title: "Hide SwiftMatrix",
            action: #selector(AppDelegate.hideSwiftMatrix(_:)),
            keyEquivalent: "h")
        hideItem.target = NSApp.delegate
        menu.addItem(hideItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: "Quit SwiftMatrix",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"))
        return menu
    }

    @objc private func toggleFloatOnTop(_ sender: Any?) {
        let willTurnOn = !isFloatingOnTop
        if willTurnOn { exitDesktopModeIfActive() }
        isFloatingOnTop.toggle()
        if isFloatingOnTop { isStaysInBackground = false }
        applyWindowLevel()
    }

    @objc private func toggleStaysInBackground(_ sender: Any?) {
        let willTurnOn = !isStaysInBackground
        if willTurnOn { exitDesktopModeIfActive() }
        isStaysInBackground.toggle()
        if isStaysInBackground { isFloatingOnTop = false }
        applyWindowLevel()
    }

    @objc private func toggleDesktopMode(_ sender: Any?) {
        if isDesktopMode {
            exitDesktopModeIfActive()
            applyWindowLevel()
        } else {
            enterDesktopMode()
            applyWindowLevel()
        }
    }

    /// Pins the window to `screen.frame`, drops opacity to 0, and parks
    /// it at desktop level — turning the rain into something that reads
    /// like an animated wallpaper. The previous opacity is snapshotted
    /// so `exitDesktopModeIfActive()` can restore it.
    private func enterDesktopMode() {
        isDesktopMode = true
        isFloatingOnTop = false
        isStaysInBackground = false
        preDesktopModeOpacity = settings.backgroundOpacity
        var updated = settings
        updated.backgroundOpacity = 0
        // Self-observed: settingsDidChange will update `settings` and
        // rebuild the renderer before this post returns (NotificationCenter
        // is synchronous).
        NotificationCenter.default.post(name: .matrixSettingsDidChange,
                                        object: updated)
    }

    /// Reverses `enterDesktopMode`. Only restores the snapshotted opacity
    /// if no one else has changed it in the meantime — if the user opened
    /// Settings and explicitly set opacity to something other than 0, we
    /// leave that alone rather than clobber their choice.
    private func exitDesktopModeIfActive() {
        guard isDesktopMode else { return }
        isDesktopMode = false
        if let prev = preDesktopModeOpacity, settings.backgroundOpacity == 0 {
            var updated = settings
            updated.backgroundOpacity = prev
            NotificationCenter.default.post(name: .matrixSettingsDidChange,
                                            object: updated)
        }
        preDesktopModeOpacity = nil
    }

    /// Maps the three mutually-exclusive z-order modes onto an
    /// `NSWindow.Level`. Stays-in-Background and Desktop Mode both use
    /// the desktop window level so the rain sits beneath all normal app
    /// windows; both also lift the screen-edge constraint via the
    /// `MatrixWindow` subclass so the user can drag/resize past the
    /// Dock and menu bar. Only Desktop Mode auto-grows the window to
    /// `screen.frame` — plain Stays-in-Background leaves the current
    /// frame alone so the user can still pick their own size.
    private func applyWindowLevel() {
        guard let window = window else { return }
        let behindEverything = isStaysInBackground || isDesktopMode
        if isFloatingOnTop {
            window.level = .floating
        } else if behindEverything {
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
        } else {
            window.level = .normal
        }
        if let matrixWindow = window as? MatrixWindow {
            matrixWindow.allowsFullScreenFrame = behindEverything
        }
        if isDesktopMode, let screenFrame = window.screen?.frame {
            window.setFrame(screenFrame, display: true, animate: true)
        }
    }

    /// Disables the yellow miniaturize button when the app is in
    /// accessory (menu-bar) mode. Without a Dock to receive a
    /// miniaturized window, the minimize action has nowhere to land and
    /// the system silently no-ops — greying the button matches the
    /// system's "not available" affordance.
    private func applyMinimizeButtonState() {
        guard let window = window else { return }
        let inAccessory = settings.hostPresence == .menuBar
        window.standardWindowButton(.miniaturizeButton)?.isEnabled = !inAccessory
    }

    @objc private func togglePinPosition(_ sender: Any?) {
        isPositionPinned.toggle()
        guard let window = window else { return }
        window.isMovable = !isPositionPinned
        // performDrag (in our mouseDown override) and the title-bar drag
        // path both consult `isMovable`, so flipping that one flag is
        // enough to actually pin the window.
        window.isMovableByWindowBackground = !isPositionPinned
    }

    private static func makeRenderer(from settings: MatrixSettingsModel) -> MatrixRenderer {
        let r = MatrixRenderer(targetColor: settings.resolvedColor,
                               encoding: settings.mode.encoding)
        r.failureBoxEnabled = settings.showFailureBox
        // The renderer fills `background` over `bounds` on every frame.
        // Use the user's chosen opacity so dragging the slider takes effect
        // immediately (combined with isOpaque toggling above).
        r.background = RGBColor(red: 0, green: 0, blue: 0,
                                alpha: CGFloat(settings.backgroundOpacity))
        // Apply persisted debug-knob overrides on top of the base settings.
        // Removal: drop this block along with DevDebugSettings.swift.
        let dbg = DevDebugSettings.load()
        r.spawnProbability  = dbg.spawnProbability
        r.fadeFactor        = dbg.fadeFactor
        r.glyphChurn        = dbg.glyphChurn
        r.fps               = dbg.fps
        r.boxIntervalTicks  = dbg.boxIntervalTicks
        r.boxVisibleTicks   = dbg.boxVisibleTicks
        return r
    }
}
