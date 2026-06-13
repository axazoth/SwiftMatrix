//
//  RootViewController.swift
//  SwiftMatrix-iOS
//
//  Hosts the MatrixUIView full-screen. Long-press anywhere brings up the
//  settings sheet. Status bar is hidden for an immersive look.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import UIKit
import MatrixCore

final class RootViewController: UIViewController {

    private var matrixView: MatrixUIView!
    private var settings = IOSSettings.load()

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
    override var childForStatusBarHidden: UIViewController? { nil }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Some iOS configurations don't re-query the status-bar prefs after
        // the launch screen unless we ask explicitly.
        setNeedsStatusBarAppearanceUpdate()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        matrixView = MatrixUIView(targetColor: settings.launchColor(),
                                  encoding: settings.mode.encoding,
                                  failureBoxEnabled: settings.showFailureBox)
        matrixView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(matrixView)
        NSLayoutConstraint.activate([
            matrixView.topAnchor.constraint(equalTo: view.topAnchor),
            matrixView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            matrixView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            matrixView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])

        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(showSettings))
        longPress.minimumPressDuration = 0.5
        view.addGestureRecognizer(longPress)
    }

    @objc private func showSettings(_ sender: UILongPressGestureRecognizer) {
        guard sender.state == .began else { return }
        let nav = UINavigationController(rootViewController: SettingsViewController(
            settings: settings,
            onSave: { [weak self] updated in
                guard let self else { return }
                self.settings = updated
                updated.save()
                self.matrixView.replaceRenderer(targetColor: updated.resolvedColor,
                                                encoding: updated.mode.encoding,
                                                failureBoxEnabled: updated.showFailureBox)
            }))
        nav.modalPresentationStyle = .formSheet
        present(nav, animated: true)
    }
}
