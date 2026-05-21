//
//  TVColorPickerViewController.swift
//  SwiftMatrix-tvOS
//
//  Custom color picker for tvOS — there's no UIKit color picker or UISlider
//  available on tvOS. Each channel gets a focusable "−" / value / "+" row;
//  pressing the buttons with the Siri Remote decrements / increments by 8
//  (out of 255). A preview swatch at the top reflects the live color, and
//  every change is committed back through the `onChange` callback.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import UIKit
import MatrixCore

final class TVColorPickerViewController: UIViewController {

    private let step: Int = 8
    private let maxValue: Int = 255

    private var color: RGBColor
    private let onChange: (RGBColor) -> Void

    private let previewView = UIView()
    private let rValueLabel = UILabel()
    private let gValueLabel = UILabel()
    private let bValueLabel = UILabel()

    init(color: RGBColor, onChange: @escaping (RGBColor) -> Void) {
        self.color = color
        self.onChange = onChange
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Custom color"
        view.backgroundColor = .black

        previewView.backgroundColor = color.uiColor
        previewView.layer.cornerRadius = 16
        previewView.layer.borderColor = UIColor.white.withAlphaComponent(0.4).cgColor
        previewView.layer.borderWidth = 1
        previewView.heightAnchor.constraint(equalToConstant: 200).isActive = true

        let rRow = makeChannelRow(label: "R", valueLabel: rValueLabel, tint: .systemRed,
                                  decAction: #selector(rDec), incAction: #selector(rInc))
        let gRow = makeChannelRow(label: "G", valueLabel: gValueLabel, tint: .systemGreen,
                                  decAction: #selector(gDec), incAction: #selector(gInc))
        let bRow = makeChannelRow(label: "B", valueLabel: bValueLabel, tint: .systemBlue,
                                  decAction: #selector(bDec), incAction: #selector(bInc))

        let stack = UIStackView(arrangedSubviews: [previewView, rRow, gRow, bRow])
        stack.axis = .vertical
        stack.spacing = 32
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 80),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -80),
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 60),
        ])

        updateLabels()
    }

    private func makeChannelRow(label: String,
                                valueLabel: UILabel,
                                tint: UIColor,
                                decAction: Selector,
                                incAction: Selector) -> UIStackView {
        let nameLabel = UILabel()
        nameLabel.text = label
        nameLabel.font = .monospacedSystemFont(ofSize: 36, weight: .semibold)
        nameLabel.textColor = tint
        nameLabel.widthAnchor.constraint(equalToConstant: 56).isActive = true

        let dec = makeStepperButton(title: "−", action: decAction)
        let inc = makeStepperButton(title: "+", action: incAction)

        valueLabel.font = .monospacedSystemFont(ofSize: 32, weight: .regular)
        valueLabel.textColor = .white
        valueLabel.textAlignment = .center
        valueLabel.widthAnchor.constraint(equalToConstant: 120).isActive = true

        let row = UIStackView(arrangedSubviews: [nameLabel, dec, valueLabel, inc])
        row.axis = .horizontal
        row.spacing = 24
        row.alignment = .center
        return row
    }

    private func makeStepperButton(title: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .monospacedSystemFont(ofSize: 36, weight: .bold)
        button.addTarget(self, action: action, for: .primaryActionTriggered)
        // tvOS focus engine respects intrinsic size for buttons; constrain to
        // a comfortable target size.
        button.widthAnchor.constraint(equalToConstant: 120).isActive = true
        button.heightAnchor.constraint(equalToConstant: 80).isActive = true
        return button
    }

    private func updateLabels() {
        rValueLabel.text = String(toByte(color.red))
        gValueLabel.text = String(toByte(color.green))
        bValueLabel.text = String(toByte(color.blue))
        previewView.backgroundColor = color.uiColor
    }

    private func toByte(_ component: CGFloat) -> Int {
        Int(round(component * CGFloat(maxValue)))
    }

    private func fromByte(_ b: Int) -> CGFloat {
        CGFloat(max(0, min(maxValue, b))) / CGFloat(maxValue)
    }

    @objc private func rDec() { adjust(\.red, by: -step) }
    @objc private func rInc() { adjust(\.red, by:  step) }
    @objc private func gDec() { adjust(\.green, by: -step) }
    @objc private func gInc() { adjust(\.green, by:  step) }
    @objc private func bDec() { adjust(\.blue, by: -step) }
    @objc private func bInc() { adjust(\.blue, by:  step) }

    private func adjust(_ keyPath: WritableKeyPath<RGBColor, CGFloat>, by delta: Int) {
        let current = toByte(color[keyPath: keyPath])
        color[keyPath: keyPath] = fromByte(current + delta)
        updateLabels()
        onChange(color)
    }
}
