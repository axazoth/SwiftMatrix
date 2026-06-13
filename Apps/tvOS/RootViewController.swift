//
//  RootViewController.swift
//  SwiftMatrix-tvOS
//
//  Hosts the MatrixUIView full-screen on the TV. Press Play/Pause on the
//  Siri Remote to bring up settings (Menu dismisses).
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import UIKit
import MatrixCore

final class RootViewController: UIViewController {

    private var matrixView: MatrixUIView!
    private var settings = TVOSSettings.load()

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

        let playPause = UITapGestureRecognizer(target: self, action: #selector(showSettings))
        playPause.allowedPressTypes = [NSNumber(value: UIPress.PressType.playPause.rawValue)]
        view.addGestureRecognizer(playPause)
    }

    @objc private func showSettings() {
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
        nav.modalPresentationStyle = .fullScreen
        present(nav, animated: true)
    }
}
