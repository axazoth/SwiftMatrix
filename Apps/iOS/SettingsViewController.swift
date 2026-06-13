//
//  SettingsViewController.swift
//  SwiftMatrix-iOS
//
//  UITableView with four sections: glyph mode, color, options, and about.
//  The color section lists the named presets followed by a "Custom…" row
//  that opens a system `UIColorPickerViewController`. Picking a preset
//  clears the custom override; picking Custom sets `settings.customColor`.
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import UIKit
import MatrixCore

final class SettingsViewController: UITableViewController {

    private var settings: IOSSettings
    private let onSave: (IOSSettings) -> Void

    init(settings: IOSSettings, onSave: @escaping (IOSSettings) -> Void) {
        self.settings = settings
        self.onSave = onSave
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "SwiftMatrix"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done, target: self, action: #selector(done))
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
    }

    @objc private func done() {
        onSave(settings)
        dismiss(animated: true)
    }

    // MARK: Data

    private enum Section: Int, CaseIterable {
        case mode, color, options, about
        var title: String {
            switch self {
            case .mode:    return "Glyph mode"
            case .color:   return "Color"
            case .options: return "Options"
            case .about:   return "About"
            }
        }
    }

    /// Row index in the color section for the "Random" entry, right after
    /// the named presets.
    private var randomColorRow: Int { ColorPreset.allCases.count }
    /// Row index in the color section that represents the "Custom…" entry.
    /// Comes after the named presets and the "Random" row.
    private var customColorRow: Int { ColorPreset.allCases.count + 1 }

    override func numberOfSections(in tableView: UITableView) -> Int { Section.allCases.count }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        Section(rawValue: section)?.title
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard let sec = Section(rawValue: section) else { return 0 }
        switch sec {
        case .mode:    return MatrixMode.allCases.count
        case .color:   return ColorPreset.allCases.count + 2   // presets + Random + Custom…
        case .options: return 1
        case .about:   return 1
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        cell.accessoryView = nil
        cell.accessoryType = .none
        cell.selectionStyle = .default

        guard let sec = Section(rawValue: indexPath.section) else { return cell }
        switch sec {
        case .mode:
            let mode = MatrixMode.allCases[indexPath.row]
            cell.textLabel?.text = mode.displayName
            cell.accessoryType = (mode == settings.mode) ? .checkmark : .none

        case .color:
            if indexPath.row == randomColorRow {
                cell.textLabel?.text = "Random"
                cell.textLabel?.font = settings.randomColor
                    ? .preferredFont(forTextStyle: .headline)
                    : .preferredFont(forTextStyle: .body)
            } else if indexPath.row == customColorRow {
                cell.textLabel?.text = "Custom…"
                let swatch = makeSwatch(color: (settings.customColor ?? settings.preset.color).uiColor)
                cell.accessoryView = swatch
                cell.textLabel?.font = (!settings.randomColor && settings.customColor != nil)
                    ? .preferredFont(forTextStyle: .headline)
                    : .preferredFont(forTextStyle: .body)
            } else {
                let preset = ColorPreset.allCases[indexPath.row]
                cell.textLabel?.text = preset.displayName
                cell.accessoryView = makeSwatch(color: preset.color.uiColor)
                let isSelected = !settings.randomColor && (settings.customColor == nil) && (preset == settings.preset)
                cell.textLabel?.font = isSelected
                    ? .preferredFont(forTextStyle: .headline)
                    : .preferredFont(forTextStyle: .body)
            }

        case .options:
            cell.textLabel?.text = "SYSTEM FAILURE overlay"
            let toggle = UISwitch()
            toggle.isOn = settings.showFailureBox
            toggle.addTarget(self, action: #selector(failureToggled(_:)), for: .valueChanged)
            cell.accessoryView = toggle
            cell.selectionStyle = .none

        case .about:
            cell.textLabel?.text = "Acknowledgements"
            cell.accessoryType = .disclosureIndicator
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let sec = Section(rawValue: indexPath.section) else { return }
        switch sec {
        case .mode:
            settings.mode = MatrixMode.allCases[indexPath.row]
            tableView.reloadSections(IndexSet(integer: Section.mode.rawValue), with: .none)
        case .color:
            if indexPath.row == randomColorRow {
                settings.randomColor = true
                tableView.reloadSections(IndexSet(integer: Section.color.rawValue), with: .none)
            } else if indexPath.row == customColorRow {
                settings.randomColor = false
                presentColorPicker()
            } else {
                settings.randomColor = false
                settings.preset = ColorPreset.allCases[indexPath.row]
                settings.customColor = nil
                tableView.reloadSections(IndexSet(integer: Section.color.rawValue), with: .none)
            }
        case .options:
            break
        case .about:
            navigationController?.pushViewController(CreditsViewController(), animated: true)
        }
    }

    @objc private func failureToggled(_ sender: UISwitch) {
        settings.showFailureBox = sender.isOn
    }

    private func makeSwatch(color: UIColor) -> UIView {
        let swatch = UIView(frame: CGRect(x: 0, y: 0, width: 22, height: 22))
        swatch.backgroundColor = color
        swatch.layer.cornerRadius = 4
        return swatch
    }

    // MARK: Custom color picker

    private func presentColorPicker() {
        let picker = UIColorPickerViewController()
        picker.title = "Custom color"
        picker.selectedColor = (settings.customColor ?? settings.preset.color).uiColor
        picker.supportsAlpha = false
        picker.delegate = self
        present(picker, animated: true)
    }
}

extension SettingsViewController: UIColorPickerViewControllerDelegate {

    func colorPickerViewController(_ viewController: UIColorPickerViewController,
                                   didSelect color: UIColor,
                                   continuously: Bool) {
        // Update live so the user sees the row swatch track their choice.
        settings.customColor = RGBColor(color)
        tableView.reloadSections(IndexSet(integer: Section.color.rawValue), with: .none)
    }
}
