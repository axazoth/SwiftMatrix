//
//  MatrixSettingsWindowController.swift
//  SwiftMatrix (macOS shared)
//
//  Programmatic NSWindowController hosting the SwiftMatrix settings UI.
//  Used in two presentations:
//    - As a sheet over the .saver's preview (System Settings → Wallpaper).
//    - As a standalone window from the dev app's Settings… menu item.
//
//  The controller is persistence-agnostic: callers pass an initial
//  MatrixSettingsModel and an `onCommit` callback that fires when the user
//  clicks OK. The .saver wraps that with ScreenSaverDefaults; the dev app
//  wraps it with UserDefaults.standard plus a settings-changed notification.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import Cocoa
import MatrixCore

final class MatrixSettingsWindowController: NSWindowController {

    /// Sentinel index appended to the color popup after the named presets.
    private static let customColorPopupIndex = ColorPreset.allCases.count

    private let modePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let colorPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let colorWell = NSColorWell(frame: .zero)
    private let colorWellRow = NSStackView()
    private let opacitySlider = NSSlider()
    private let opacityValueLabel = NSTextField(labelWithString: "")
    private let failureBoxCheckbox = NSButton(checkboxWithTitle: "Show SYSTEM FAILURE overlay periodically",
                                              target: nil, action: nil)
    // macOS host-window picker. Shown only when onInstallSaver != nil
    // (i.e. from the dev app's Settings… window, not the saver's
    // configure sheet — those settings don't apply to a hosted .saver).
    // Single picker rather than two checkboxes because the two states are
    // mutually exclusive: either the app appears in the Dock (regular
    // activation, no menu-bar icon) or it appears as a menu-bar status
    // item (accessory activation, no Dock icon).
    private let hostPresencePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let creditsButton = NSButton(title: "Credits…", target: nil, action: nil)
    private let installSaverButton = NSButton(title: "Install Screen Saver…", target: nil, action: nil)
    private let cancelButton = NSButton(title: "Cancel", target: nil, action: nil)
    private let okButton = NSButton(title: "OK", target: nil, action: nil)

    private var settings: MatrixSettingsModel
    /// Snapshot of `settings` at the time the window was constructed. Used
    /// to revert live-previewed changes (currently just `backgroundOpacity`)
    /// when the user clicks Cancel instead of OK.
    private let originalSettings: MatrixSettingsModel
    private let onCommit: (MatrixSettingsModel) -> Void
    private let onInstallSaver: (() -> Void)?
    private let showDebugKnobs: Bool
    private var creditsWindowController: CreditsWindowController?

    // Debug-knob UI (constructed only when showDebugKnobs is true).
    // One slider + label pair per knob; one shared @objc action that
    // dispatches via the slider's `tag` (see `DebugKnobTag`).
    private let spawnProbabilitySlider  = NSSlider()
    private let fadeFactorSlider        = NSSlider()
    private let glyphChurnSlider        = NSSlider()
    private let fpsSlider               = NSSlider()
    private let boxIntervalSlider       = NSSlider()
    private let boxVisibleSlider        = NSSlider()
    private let spawnProbabilityLabel   = NSTextField(labelWithString: "")
    private let fadeFactorLabel         = NSTextField(labelWithString: "")
    private let glyphChurnLabel         = NSTextField(labelWithString: "")
    private let fpsLabel                = NSTextField(labelWithString: "")
    private let boxIntervalLabel        = NSTextField(labelWithString: "")
    private let boxVisibleLabel         = NSTextField(labelWithString: "")
    private var debugSettings = DevDebugSettings.load()

    /// Identifies which knob fired the shared `knobChanged(_:)` action.
    /// Sender's `tag` carries the rawValue.
    private enum DebugKnobTag: Int {
        case spawnProbability = 1
        case fadeFactor
        case glyphChurn
        case fps
        case boxIntervalTicks
        case boxVisibleTicks
    }

    /// Designated initializer. The controller takes a snapshot of `settings`
    /// and only fires `onCommit` if the user clicks OK; Cancel discards.
    /// `onInstallSaver` is shown as an "Install Screen Saver…" button when
    /// non-nil. Pass nil from the saver's own configure sheet (where it'd
    /// be nonsensical) and a real callback from the dev app's Settings window.
    /// `showDebugKnobs` adds a "Debug" section with sliders for renderer
    /// knobs that aren't part of MatrixSettingsModel — used by the dev app
    /// in DEBUG builds to tune values live; defaults off everywhere else.
    init(settings: MatrixSettingsModel,
         onCommit: @escaping (MatrixSettingsModel) -> Void,
         onInstallSaver: (() -> Void)? = nil,
         showDebugKnobs: Bool = false) {
        self.settings = settings
        self.originalSettings = settings
        self.onCommit = onCommit
        self.onInstallSaver = onInstallSaver
        self.showDebugKnobs = showDebugKnobs
        // Base height (no extras) + 40px when the dev-app "Show in" picker
        // is shown + 140px when the debug-knob section is on (down from
        // 280 when 6 knobs were visible — 3 are currently commented out).
        var height: CGFloat = 260
        if onInstallSaver != nil { height += 40 }
        if showDebugKnobs { height += 140 }
        let width: CGFloat = showDebugKnobs ? 520 : 460
        let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                           styleMask: [.titled, .closable],
                           backing: .buffered,
                           defer: false)
        win.title = "SwiftMatrix Settings"
        win.isReleasedWhenClosed = false
        super.init(window: win)
        buildLayout()
        loadIntoUI()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func buildLayout() {
        guard let content = window?.contentView else { return }

        MatrixMode.allCases.forEach { modePopup.addItem(withTitle: $0.displayName) }
        modePopup.target = self
        modePopup.action = #selector(modeChanged(_:))
        let modeRow = NSStackView(views: [NSTextField(labelWithString: "Mode:"), modePopup])
        modeRow.orientation = .horizontal
        modeRow.spacing = 8

        ColorPreset.allCases.forEach { colorPopup.addItem(withTitle: $0.displayName) }
        colorPopup.menu?.addItem(NSMenuItem.separator())
        colorPopup.addItem(withTitle: "Custom…")
        colorPopup.target = self
        colorPopup.action = #selector(colorChanged(_:))
        let colorRow = NSStackView(views: [NSTextField(labelWithString: "Color:"), colorPopup])
        colorRow.orientation = .horizontal
        colorRow.spacing = 8

        colorWell.target = self
        colorWell.action = #selector(colorWellChanged(_:))
        colorWell.setContentHuggingPriority(.defaultLow, for: .horizontal)
        colorWellRow.orientation = .horizontal
        colorWellRow.spacing = 8
        colorWellRow.addArrangedSubview(NSTextField(labelWithString: "Custom color:"))
        colorWellRow.addArrangedSubview(colorWell)

        // Background opacity slider. Continuous so the user sees the rain
        // composite through immediately while dragging.
        opacitySlider.minValue = 0.0
        opacitySlider.maxValue = 1.0
        opacitySlider.isContinuous = true
        opacitySlider.target = self
        opacitySlider.action = #selector(opacityChanged(_:))
        opacitySlider.widthAnchor.constraint(equalToConstant: 240).isActive = true
        opacityValueLabel.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        opacityValueLabel.widthAnchor.constraint(equalToConstant: 60).isActive = true
        let opacityNameLabel = NSTextField(labelWithString: "Background opacity:")
        opacityNameLabel.widthAnchor.constraint(equalToConstant: 140).isActive = true
        let opacityRow = NSStackView(views: [opacityNameLabel, opacitySlider, opacityValueLabel])
        opacityRow.orientation = .horizontal
        opacityRow.spacing = 8

        failureBoxCheckbox.target = self
        failureBoxCheckbox.action = #selector(failureBoxToggled(_:))

        HostPresence.allCases.forEach { hostPresencePopup.addItem(withTitle: $0.displayName) }
        hostPresencePopup.target = self
        hostPresencePopup.action = #selector(hostPresenceChanged(_:))
        let hostPresenceRow = NSStackView(views: [
            NSTextField(labelWithString: "Show in:"),
            hostPresencePopup,
        ])
        hostPresenceRow.orientation = .horizontal
        hostPresenceRow.spacing = 8

        creditsButton.target = self; creditsButton.action = #selector(creditsClicked(_:))
        cancelButton.target = self; cancelButton.action = #selector(cancelClicked(_:))
        okButton.target = self; okButton.action = #selector(okClicked(_:))
        okButton.keyEquivalent = "\r"

        installSaverButton.target = self
        installSaverButton.action = #selector(installSaverClicked(_:))
        installSaverButton.isHidden = (onInstallSaver == nil)

        let buttons = NSStackView(views: [creditsButton, installSaverButton, NSView(), cancelButton, okButton])
        buttons.orientation = .horizontal
        buttons.spacing = 8
        buttons.distribution = .fill

        var rows: [NSView] = [modeRow, colorRow, colorWellRow, opacityRow, failureBoxCheckbox]
        // "Show in" picker only applies when the host is a standalone
        // macOS app (the dev app). The saver's configure sheet runs inside
        // legacyScreenSaver.appex where neither Dock nor menu-bar exists.
        if onInstallSaver != nil {
            rows.append(hostPresenceRow)
        }
        if showDebugKnobs {
            let separator = NSBox()
            separator.boxType = .separator
            rows.append(separator)

            let header = NSTextField(labelWithString: "Debug — renderer knobs (dev app, DEBUG only):")
            header.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
            rows.append(header)

            rows.append(buildKnobRow(label: "Spawn density:",
                                     slider: spawnProbabilitySlider,
                                     valueLabel: spawnProbabilityLabel,
                                     min: 0.001, max: 0.20,
                                     tag: .spawnProbability))
            rows.append(buildKnobRow(label: "Fade factor:",
                                     slider: fadeFactorSlider,
                                     valueLabel: fadeFactorLabel,
                                     min: 0.70,  max: 0.99,
                                     tag: .fadeFactor))
            // Hidden 2026-05-17 — leaving the plumbing intact so toggling
            // them back on is a comment-flip. Glyph churn and the SYSTEM
            // FAILURE box timing knobs aren't currently being iterated on.
            //
            // rows.append(buildKnobRow(label: "Glyph churn:",
            //                          slider: glyphChurnSlider,
            //                          valueLabel: glyphChurnLabel,
            //                          min: 0.0,   max: 0.30,
            //                          tag: .glyphChurn))
            rows.append(buildKnobRow(label: "FPS:",
                                     slider: fpsSlider,
                                     valueLabel: fpsLabel,
                                     min: 6,     max: 60,
                                     tag: .fps))
            // rows.append(buildKnobRow(label: "Box interval (ticks):",
            //                          slider: boxIntervalSlider,
            //                          valueLabel: boxIntervalLabel,
            //                          min: 60,    max: 2000,
            //                          tag: .boxIntervalTicks))
            // rows.append(buildKnobRow(label: "Box visible (ticks):",
            //                          slider: boxVisibleSlider,
            //                          valueLabel: boxVisibleLabel,
            //                          min: 12,    max: 300,
            //                          tag: .boxVisibleTicks))
            //
            // let boxNote = NSTextField(labelWithString: "(Box interval/visible only matter when SYSTEM FAILURE overlay is on.)")
            // boxNote.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            // boxNote.textColor = .secondaryLabelColor
            // rows.append(boxNote)

            let resetButton = NSButton(title: "Reset debug knobs",
                                       target: self,
                                       action: #selector(resetDebugKnobs(_:)))
            rows.append(resetButton)
        }
        rows.append(buttons)

        let stack = NSStackView(views: rows)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        stack.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            buttons.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32),
        ])
    }

    private func loadIntoUI() {
        let modeIdx = MatrixMode.allCases.firstIndex(of: settings.mode) ?? 0
        modePopup.selectItem(at: modeIdx)
        if let custom = settings.customColor {
            colorPopup.selectItem(at: Self.customColorPopupIndex)
            colorWell.color = custom.nsColor
            colorWellRow.isHidden = false
        } else {
            let idx = ColorPreset.allCases.firstIndex(of: settings.preset) ?? 0
            colorPopup.selectItem(at: idx)
            colorWell.color = settings.preset.color.nsColor
            colorWellRow.isHidden = true
        }
        failureBoxCheckbox.state = settings.showFailureBox ? .on : .off
        opacitySlider.doubleValue = settings.backgroundOpacity
        updateOpacityLabel()
        let presenceIdx = HostPresence.allCases.firstIndex(of: settings.hostPresence) ?? 0
        hostPresencePopup.selectItem(at: presenceIdx)

        if showDebugKnobs {
            loadDebugKnobsIntoUI()
        }
    }

    private func updateOpacityLabel() {
        opacityValueLabel.stringValue = String(format: "%.2f", settings.backgroundOpacity)
    }

    @objc private func opacityChanged(_ sender: NSSlider) {
        settings.backgroundOpacity = sender.doubleValue
        updateOpacityLabel()
        postLiveSettingsChange()
    }

    // MARK: - Debug knobs

    private func buildKnobRow(label: String,
                              slider: NSSlider,
                              valueLabel: NSTextField,
                              min: Double,
                              max: Double,
                              tag: DebugKnobTag) -> NSStackView {
        slider.minValue = min
        slider.maxValue = max
        slider.isContinuous = true
        slider.tag = tag.rawValue
        slider.target = self
        slider.action = #selector(knobChanged(_:))
        slider.widthAnchor.constraint(equalToConstant: 240).isActive = true

        valueLabel.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        valueLabel.widthAnchor.constraint(equalToConstant: 60).isActive = true

        let nameLabel = NSTextField(labelWithString: label)
        nameLabel.widthAnchor.constraint(equalToConstant: 140).isActive = true

        let row = NSStackView(views: [nameLabel, slider, valueLabel])
        row.orientation = .horizontal
        row.spacing = 8
        return row
    }

    @objc private func knobChanged(_ sender: NSSlider) {
        guard let tag = DebugKnobTag(rawValue: sender.tag) else { return }
        switch tag {
        case .spawnProbability: debugSettings.spawnProbability = sender.doubleValue
        case .fadeFactor:       debugSettings.fadeFactor       = CGFloat(sender.doubleValue)
        case .glyphChurn:       debugSettings.glyphChurn       = sender.doubleValue
        case .fps:              debugSettings.fps              = sender.doubleValue
        case .boxIntervalTicks: debugSettings.boxIntervalTicks = Int(sender.doubleValue.rounded())
        case .boxVisibleTicks:  debugSettings.boxVisibleTicks  = Int(sender.doubleValue.rounded())
        }
        debugSettings.save()
        updateDebugKnobLabels()
        NotificationCenter.default.post(name: .devDebugSettingsDidChange,
                                        object: debugSettings)
    }

    @objc private func resetDebugKnobs(_ sender: Any) {
        debugSettings = .defaults
        DevDebugSettings.clear()
        loadDebugKnobsIntoUI()
        NotificationCenter.default.post(name: .devDebugSettingsDidChange,
                                        object: debugSettings)
    }

    /// Pushes `debugSettings` into every slider + value label.
    private func loadDebugKnobsIntoUI() {
        spawnProbabilitySlider.doubleValue = debugSettings.spawnProbability
        fadeFactorSlider.doubleValue       = Double(debugSettings.fadeFactor)
        glyphChurnSlider.doubleValue       = debugSettings.glyphChurn
        fpsSlider.doubleValue              = debugSettings.fps
        boxIntervalSlider.doubleValue      = Double(debugSettings.boxIntervalTicks)
        boxVisibleSlider.doubleValue       = Double(debugSettings.boxVisibleTicks)
        updateDebugKnobLabels()
    }

    private func updateDebugKnobLabels() {
        spawnProbabilityLabel.stringValue = String(format: "%.3f", debugSettings.spawnProbability)
        fadeFactorLabel.stringValue       = String(format: "%.3f", Double(debugSettings.fadeFactor))
        glyphChurnLabel.stringValue       = String(format: "%.3f", debugSettings.glyphChurn)
        fpsLabel.stringValue              = String(format: "%.0f", debugSettings.fps)
        boxIntervalLabel.stringValue      = String(debugSettings.boxIntervalTicks)
        boxVisibleLabel.stringValue       = String(debugSettings.boxVisibleTicks)
    }

    @objc private func failureBoxToggled(_ sender: NSButton) {
        settings.showFailureBox = (sender.state == .on)
    }

    @objc private func hostPresenceChanged(_ sender: NSPopUpButton) {
        let idx = sender.indexOfSelectedItem
        guard idx >= 0 && idx < HostPresence.allCases.count else { return }
        settings.hostPresence = HostPresence.allCases[idx]
        postLiveSettingsChange()
    }

    @objc private func modeChanged(_ sender: NSPopUpButton) {
        settings.mode = MatrixMode.allCases[sender.indexOfSelectedItem]
        postLiveSettingsChange()
    }

    @objc private func colorChanged(_ sender: NSPopUpButton) {
        let idx = sender.indexOfSelectedItem
        if idx == Self.customColorPopupIndex {
            // Switching to Custom — seed the color well from the previous
            // resolved color if no custom was previously set, reveal the
            // well, and open the system color panel so the user doesn't
            // have to make a second click on the well itself.
            if settings.customColor == nil {
                settings.customColor = settings.preset.color
                colorWell.color = settings.preset.color.nsColor
            }
            colorWellRow.isHidden = false
            colorWell.activate(true)
        } else if idx >= 0 && idx < ColorPreset.allCases.count {
            settings.preset = ColorPreset.allCases[idx]
            settings.customColor = nil
            colorWellRow.isHidden = true
            // Deactivating disconnects the color panel from the well so
            // it stops mirroring picker drags after the user switches
            // back to a named preset.
            colorWell.deactivate()
        }
        postLiveSettingsChange()
    }

    @objc private func colorWellChanged(_ sender: NSColorWell) {
        settings.customColor = MatrixCore.RGBColor(sender.color)
        postLiveSettingsChange()
    }

    /// Shared live-apply hook for mode / color / opacity / host changes.
    /// The dev-app `MatrixView` observes this notification and rebuilds
    /// the renderer from `settings`; the saver's configure sheet has no
    /// observer, so this is a no-op there.
    private func postLiveSettingsChange() {
        NotificationCenter.default.post(name: .matrixSettingsDidChange,
                                        object: settings)
    }

    @objc private func creditsClicked(_ sender: Any) {
        guard let parent = window else { return }
        if creditsWindowController == nil {
            creditsWindowController = CreditsWindowController()
        }
        creditsWindowController?.presentAsSheet(over: parent)
    }

    @objc private func installSaverClicked(_ sender: Any) {
        onInstallSaver?()
    }

    @objc private func cancelClicked(_ sender: Any) {
        // Every field is live-previewed now (mode, color, opacity, host
        // presence). If anything diverged from the snapshot, post the
        // snapshot so the renderer + host roll back to their pre-window
        // state. `MatrixSettingsModel` is `Equatable`, so the full-value
        // compare is enough.
        if settings != originalSettings {
            NotificationCenter.default.post(name: .matrixSettingsDidChange,
                                            object: originalSettings)
        }
        endPresentation()
    }

    @objc private func okClicked(_ sender: Any) {
        onCommit(settings)
        endPresentation()
    }

    /// Closes the window whether it was presented as a sheet or standalone.
    private func endPresentation() {
        guard let win = window else { return }
        if let parent = win.sheetParent {
            parent.endSheet(win)
        } else {
            close()
        }
    }
}
