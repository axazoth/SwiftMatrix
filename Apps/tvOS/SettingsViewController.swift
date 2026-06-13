//
//  SettingsViewController.swift
//  SwiftMatrix-tvOS
//
//  UITableView with the same section layout as iOS. The color section
//  lists the named presets followed by a "Custom…" row that pushes a
//  `TVColorPickerViewController` (the tvOS RGB picker — there's no
//  UIColorPicker on tvOS).
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import UIKit
import MatrixCore

final class SettingsViewController: UITableViewController {

    private var settings: TVOSSettings
    private let onSave: (TVOSSettings) -> Void

    init(settings: TVOSSettings, onSave: @escaping (TVOSSettings) -> Void) {
        self.settings = settings
        self.onSave = onSave
        super.init(style: .grouped)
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
    private var customColorRow: Int { ColorPreset.allCases.count + 1 }

    override func numberOfSections(in tableView: UITableView) -> Int { Section.allCases.count }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        Section(rawValue: section)?.title
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard let sec = Section(rawValue: section) else { return 0 }
        switch sec {
        case .mode:    return MatrixMode.allCases.count
        case .color:   return ColorPreset.allCases.count + 2  // presets + Random + Custom…
        case .options: return 1
        case .about:   return 1
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        cell.accessoryView = nil
        cell.accessoryType = .none

        guard let sec = Section(rawValue: indexPath.section) else { return cell }
        switch sec {
        case .mode:
            let mode = MatrixMode.allCases[indexPath.row]
            cell.textLabel?.text = mode.displayName
            cell.accessoryType = (mode == settings.mode) ? .checkmark : .none

        case .color:
            if indexPath.row == randomColorRow {
                cell.textLabel?.text = "Random"
                cell.accessoryType = settings.randomColor ? .checkmark : .none
            } else if indexPath.row == customColorRow {
                cell.textLabel?.text = "Custom…"
                let swatch = makeSwatch(color: (settings.customColor ?? settings.preset.color).uiColor)
                cell.accessoryView = swatch
                cell.accessoryType = (!settings.randomColor && settings.customColor != nil) ? .checkmark : .none
            } else {
                let preset = ColorPreset.allCases[indexPath.row]
                cell.textLabel?.text = preset.displayName
                cell.accessoryView = makeSwatch(color: preset.color.uiColor)
                let isSelected = !settings.randomColor && (settings.customColor == nil) && (preset == settings.preset)
                cell.accessoryType = isSelected ? .checkmark : .none
            }

        case .options:
            cell.textLabel?.text = settings.showFailureBox
                ? "SYSTEM FAILURE overlay: ON"
                : "SYSTEM FAILURE overlay: OFF"

        case .about:
            cell.textLabel?.text = "Acknowledgements"
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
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
                pushCustomColorPicker()
            } else {
                settings.randomColor = false
                settings.preset = ColorPreset.allCases[indexPath.row]
                settings.customColor = nil
                tableView.reloadSections(IndexSet(integer: Section.color.rawValue), with: .none)
            }
        case .options:
            settings.showFailureBox.toggle()
            tableView.reloadSections(IndexSet(integer: Section.options.rawValue), with: .none)
        case .about:
            navigationController?.pushViewController(CreditsViewController(), animated: true)
        }
    }

    private func makeSwatch(color: UIColor) -> UIView {
        let swatch = UIView(frame: CGRect(x: 0, y: 0, width: 36, height: 36))
        swatch.backgroundColor = color
        swatch.layer.cornerRadius = 6
        return swatch
    }

    private func pushCustomColorPicker() {
        let seed = settings.customColor ?? settings.preset.color
        let picker = TVColorPickerViewController(color: seed) { [weak self] updated in
            guard let self else { return }
            self.settings.customColor = updated
            self.tableView.reloadSections(IndexSet(integer: Section.color.rawValue), with: .none)
        }
        navigationController?.pushViewController(picker, animated: true)
    }
}
