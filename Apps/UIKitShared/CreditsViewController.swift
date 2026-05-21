//
//  CreditsViewController.swift
//  SwiftMatrix (UIKit — shared between iOS and tvOS settings flows)
//
//  Scrollable, non-editable UITextView that displays
//  MatrixCore.Acknowledgements.text. tvOS uses a larger monospace font for
//  legibility at 10-foot distance; UITextView scrolls via Siri Remote drag
//  on tvOS 15+.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import UIKit
import MatrixCore

final class CreditsViewController: UIViewController {

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Acknowledgements"

        let textView = UITextView()
        textView.text = Acknowledgements.text
        #if os(tvOS)
        // `isEditable` is unavailable on tvOS — UITextView there is non-editable
        // by design (no keyboard input from the focus engine).
        view.backgroundColor = .black
        textView.font = .monospacedSystemFont(ofSize: 24, weight: .regular)
        textView.textColor = .white
        textView.backgroundColor = .clear
        textView.textContainerInset = UIEdgeInsets(top: 24, left: 64, bottom: 24, right: 64)
        #else
        view.backgroundColor = .systemBackground
        textView.isEditable = false
        textView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        #endif
        textView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(textView)
        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            textView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            textView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
        ])
    }
}
