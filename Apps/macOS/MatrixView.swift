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
        self.renderer = MatrixView.makeRenderer(from: settings, rollRandom: true)
        super.init(frame: frameRect)
    }

    required init?(coder: NSCoder) {
        self.renderer = MatrixView.makeRenderer(from: settings, rollRandom: true)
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
            // (`mouseEntered`/`mouseExited`). This replaces the older
            // "Hide Title Bar" right-click toggle.
            //
            // `.fullSizeContentView` is declared in the storyboard, NOT
            // inserted here: flipping it on after the window exists makes
            // AppKit re-add the content view *above* NSTitlebarContainerView,
            // which buries the traffic lights under the rain — they render
            // beneath an opaque view and every click falls through to the
            // drag handler. Set at window creation, the titlebar container
            // stays on top and the buttons stay clickable.
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            setTrafficLightsVisible(false, animated: false)
            applyMinimizeButtonState()
            applyWindowTransparency()
            updateRenderingActive()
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
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(occlusionStateChanged(_:)),
                name: NSWindow.didChangeOcclusionStateNotification,
                object: window)
            applyLaunchModeOverrideIfNeeded()
        } else {
            renderer.stop()
            NotificationCenter.default.removeObserver(self, name: .matrixSettingsDidChange, object: nil)
            NotificationCenter.default.removeObserver(self, name: .devDebugSettingsDidChange, object: nil)
            NotificationCenter.default.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        }
    }

    // MARK: - Render-loop lifecycle

    /// Single gate for the tick timer: run only while some part of the
    /// window is actually on screen. Occlusion covers every invisible
    /// state — Hide SwiftMatrix (`orderOut`/`NSApp.hide`), miniaturization,
    /// and a Desktop Mode window fully covered by other windows — so the
    /// simulation (and, in Desktop Mode, the full draw pass) stops costing
    /// CPU the moment nobody can see it.
    private func updateRenderingActive() {
        renderer.stop()
        guard let window, window.occlusionState.contains(.visible) else { return }
        renderer.startTicking { [weak self] in self?.setNeedsDisplay(self?.bounds ?? .zero) }
        setNeedsDisplay(bounds)
    }

    @objc private func occlusionStateChanged(_ note: Notification) {
        updateRenderingActive()
    }

    /// With `.fullSizeContentView`, this view overlaps the titlebar region,
    /// so sibling z-order in the frame view decides what's visible and
    /// clickable. Two siblings matter, and the rain content view must land
    /// *between* them (bottom → top):
    ///
    ///     NSVisualEffectView (backdrop)  <  MatrixView (rain)  <  NSTitlebarContainerView
    ///
    /// - **Below the titlebar container**: the hover-reveal traffic lights
    ///   live in that container; if the rain sits above it the buttons are
    ///   buried (they fade in invisibly and every click falls through to the
    ///   drag handler).
    /// - **Above the backdrop**: mutating the window background makes AppKit
    ///   (re)insert a backdrop `NSVisualEffectView`. On macOS 26 that view is
    ///   *full-window* sized, so sinking the rain to the absolute bottom puts
    ///   it behind an opaque grey material — the whole window renders grey.
    ///
    /// `sortSubviews` reorders siblings in place (no remove/re-add, so layout
    /// constraints survive). Re-run after every window-background mutation.
    private func sinkContentViewBelowTitlebar() {
        guard let window,
              let content = window.contentView,
              let frameView = content.superview else { return }
        frameView.sortSubviews({ a, b, ctx in
            let content = Unmanaged<NSView>.fromOpaque(ctx!).takeUnretainedValue()
            // Higher rank = higher in z-order (drawn later, on top).
            func rank(_ v: NSView) -> Int {
                if v === content { return 1 }
                if String(describing: type(of: v)) == "NSTitlebarContainerView" { return 2 }
                return 0   // backdrop material + any other siblings stay at the bottom
            }
            let ra = rank(a), rb = rank(b)
            if ra == rb { return .orderedSame }
            return ra < rb ? .orderedAscending : .orderedDescending
        }, context: Unmanaged.passUnretained(content).toOpaque())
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
        // Re-assert the z-order right before revealing the buttons: AppKit
        // rebuilds the frame view's children on some window mutations, and
        // a stale order leaves the lights invisible and unclickable.
        sinkContentViewBelowTitlebar()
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
        // Rebuilding the renderer means a fresh GlyphAtlas (PNG decode +
        // full-bitmap retint + 208 crops) and a visual rain reset, so do it
        // only when something the atlas/model actually depends on changed.
        // Opacity and the failure-box flag are live renderer properties —
        // the continuous opacity slider would otherwise rebuild the atlas
        // dozens of times per second while dragging.
        let needsRebuild = updated.resolvedColor != settings.resolvedColor
            || updated.mode != settings.mode
        settings = updated
        if needsRebuild {
            renderer.stop()
            renderer = MatrixView.makeRenderer(from: updated)
            updateRenderingActive()
        } else {
            renderer.failureBoxEnabled = updated.showFailureBox
            renderer.background = RGBColor(red: 0, green: 0, blue: 0,
                                           alpha: CGFloat(updated.backgroundOpacity))
        }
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
            updateRenderingActive()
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
        // Mutating the window background makes AppKit rebuild the frame
        // view's children (the backdrop NSVisualEffectView comes and goes)
        // and the rebuilt order puts the content view back on top of the
        // titlebar container. Re-sink after every transparency change.
        sinkContentViewBelowTitlebar()
    }

    // MARK: - Right-click context menu + window controls

    /// Transient session state for the window-behavior toggles. These
    /// are deliberately not persisted to UserDefaults. The three z-order
    /// modes (`isFloatingOnTop`, `isStaysInBackground`, `isDesktopMode`)
    /// are mutually exclusive — turning one on clears the other two.
    /// Desktop Mode additionally pins opacity to 0, snaps the window to
    /// `screen.frame`, and switches the window to a borderless style
    /// (no titlebar, traffic lights, or rounded corners — those would
    /// otherwise show through at low opacity, breaking the "animated
    /// wallpaper" effect). `preDesktopModeOpacity` and
    /// `preDesktopModeStyleMask` snapshot the user's previous values so
    /// toggling Desktop Mode off restores them.
    private var isFloatingOnTop = false
    private var isStaysInBackground = false
    private var isDesktopMode = false
    private var isPositionPinned = false
    private var preDesktopModeOpacity: Double?
    private var preDesktopModeStyleMask: NSWindow.StyleMask?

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

    /// Automation/test hook. When the `SWIFTMATRIX_LAUNCH_MODE` environment
    /// variable is set to `desktop`, `background`, or `float`, the dev app
    /// enters that z-order mode at launch — letting a UI/AX test reach a
    /// state (notably Desktop Mode's borderless window) that is otherwise
    /// only reachable through the right-click menu. Env-var gated, so it is
    /// inert in normal use; intentionally present in every build config
    /// (including Release) so the same tests can drive shipping builds.
    /// Unknown or empty values no-op.
    private func applyLaunchModeOverrideIfNeeded() {
        guard let raw = ProcessInfo.processInfo.environment["SWIFTMATRIX_LAUNCH_MODE"] else { return }
        let mode = raw.lowercased()
        // Defer one runloop turn so the window is fully realized and our own
        // `.matrixSettingsDidChange` observer is live (enterDesktopMode posts
        // through it to drop opacity and rebuild the renderer).
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            switch mode {
            case "desktop":    if !self.isDesktopMode { self.toggleDesktopMode(nil) }
            case "background": if !self.isStaysInBackground { self.toggleStaysInBackground(nil) }
            case "float":      if !self.isFloatingOnTop { self.toggleFloatOnTop(nil) }
            default: break
            }
        }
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
        if let window = window {
            preDesktopModeStyleMask = window.styleMask
            window.styleMask = [.borderless]
            // Switching to borderless drops key status; re-assert it so the
            // active app keeps a valid key window and the menu bar stays
            // responsive (MatrixWindow.canBecomeKey makes this possible).
            window.makeKey()
        }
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
        if let mask = preDesktopModeStyleMask, let window = window {
            window.styleMask = mask
            // Restoring the titled mask rebuilds the titlebar container;
            // re-assert the content-below-titlebar order so the rebuilt
            // traffic lights stay visible and clickable.
            sinkContentViewBelowTitlebar()
        }
        preDesktopModeStyleMask = nil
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

    /// `rollRandom` is true only on the cold-start path (the view's own
    /// initializers). The live-settings rebuild (`settingsDidChange`) leaves
    /// it false so dragging a slider in the Settings window doesn't re-roll a
    /// "Random" tint on every change — the pick stays fixed for the session.
    private static func makeRenderer(from settings: MatrixSettingsModel,
                                     rollRandom: Bool = false) -> MatrixRenderer {
        let r = MatrixRenderer(targetColor: rollRandom ? settings.launchColor() : settings.resolvedColor,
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
