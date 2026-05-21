//
//  CreditsWindowController.swift
//  SwiftMatrix (macOS — shared between the dev app and the .saver config sheet)
//
//  A simple NSWindowController hosting a scrollable, read-only NSTextView
//  that displays MatrixCore.Acknowledgements.text. Supports two presentation
//  modes:
//    - present()                  — standalone window (used by the dev app)
//    - presentAsSheet(over:)      — modal sheet (used by the .saver, which
//                                   already runs inside a sheet host)
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import Cocoa
import MatrixCore

final class CreditsWindowController: NSWindowController {

    private let doneButton = NSButton(title: "Done", target: nil, action: nil)

    convenience init() {
        let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 480),
                           styleMask: [.titled, .closable, .resizable, .miniaturizable],
                           backing: .buffered,
                           defer: false)
        win.title = "Acknowledgements"
        win.isReleasedWhenClosed = false
        self.init(window: win)
        buildLayout()
    }

    private func buildLayout() {
        guard let content = window?.contentView else { return }

        let scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = false
        scroll.borderType = .noBorder

        let textView = NSTextView()
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = true
        textView.backgroundColor = .textBackgroundColor
        textView.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        textView.string = Acknowledgements.text
        textView.textContainerInset = NSSize(width: 12, height: 12)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true

        scroll.documentView = textView

        doneButton.target = self
        doneButton.action = #selector(doneClicked(_:))
        doneButton.keyEquivalent = "\r"
        doneButton.translatesAutoresizingMaskIntoConstraints = false

        content.addSubview(scroll)
        content.addSubview(doneButton)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: content.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: doneButton.topAnchor, constant: -12),
            doneButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            doneButton.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -12),
        ])
    }

    func present() {
        window?.center()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func presentAsSheet(over parent: NSWindow) {
        guard let win = window else { return }
        parent.beginSheet(win, completionHandler: nil)
    }

    @objc private func doneClicked(_ sender: Any) {
        guard let win = window else { return }
        if let parent = win.sheetParent {
            parent.endSheet(win)
        } else {
            close()
        }
    }
}
