//
//  MatrixSettingsModelTests.swift
//  MatrixCoreTests
//
//  Round-trip tests for the cross-platform settings model:
//    - default values
//    - Codable round-trip (covers any future iCloud/JSON path)
//    - UserDefaults persistence using an isolated suite name (does not touch
//      system defaults).
//
//  Copyright © 2026 Steven Berstler <axazoth@gmail.com>. (BSD 3-Clause)
//

import XCTest
@testable import MatrixCore

final class MatrixSettingsModelTests: XCTestCase {

    /// Each test gets a private UserDefaults suite so they can't pollute the
    /// real user's preferences (or each other).
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "MatrixSettingsModelTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    // MARK: Defaults

    func testDefault_matchesDocumentedValues() {
        let m = MatrixSettingsModel.default
        XCTAssertEqual(m.mode, .matrix)
        XCTAssertEqual(m.preset, .green)
        XCTAssertNil(m.customColor)
        XCTAssertEqual(m.backgroundOpacity, 1.0)
        XCTAssertFalse(m.showFailureBox)
        XCTAssertEqual(m.hostPresence, .dock)
    }

    func testDefaultInit_matchesDefaultConstant() {
        XCTAssertEqual(MatrixSettingsModel(), MatrixSettingsModel.default)
    }

    func testCustomInit_storesAllFields() {
        let m = MatrixSettingsModel(mode: .hex, preset: .amber, showFailureBox: true)
        XCTAssertEqual(m.mode, .hex)
        XCTAssertEqual(m.preset, .amber)
        XCTAssertTrue(m.showFailureBox)
    }

    // MARK: Codable

    func testCodable_roundTripsAllFields() throws {
        for mode in MatrixMode.allCases {
            for preset in ColorPreset.allCases {
                for failure in [false, true] {
                    let original = MatrixSettingsModel(mode: mode, preset: preset, showFailureBox: failure)
                    let data = try JSONEncoder().encode(original)
                    let decoded = try JSONDecoder().decode(MatrixSettingsModel.self, from: data)
                    XCTAssertEqual(decoded, original)
                }
            }
        }
    }

    // MARK: UserDefaults persistence

    func testLoad_fromEmptyDefaultsReturnsDefault() {
        XCTAssertEqual(MatrixSettingsModel.load(from: defaults), .default)
    }

    func testSaveLoad_roundTripsModel() {
        let original = MatrixSettingsModel(mode: .hex, preset: .cyan, showFailureBox: true)
        original.save(to: defaults)
        let loaded = MatrixSettingsModel.load(from: defaults)
        XCTAssertEqual(loaded, original)
    }

    func testSaveLoad_roundTripsAllModeValues() {
        for mode in MatrixMode.allCases {
            let original = MatrixSettingsModel(mode: mode, preset: .green, showFailureBox: false)
            original.save(to: defaults)
            XCTAssertEqual(MatrixSettingsModel.load(from: defaults).mode, mode)
        }
    }

    func testSaveLoad_roundTripsAllPresetValues() {
        for preset in ColorPreset.allCases {
            let original = MatrixSettingsModel(mode: .matrix, preset: preset, showFailureBox: false)
            original.save(to: defaults)
            XCTAssertEqual(MatrixSettingsModel.load(from: defaults).preset, preset)
        }
    }

    func testLoad_invalidModeStringFallsBackToDefault() {
        defaults.set("not-a-mode", forKey: MatrixSettingsModel.Key.mode)
        XCTAssertEqual(MatrixSettingsModel.load(from: defaults).mode, MatrixSettingsModel.default.mode)
    }

    func testLoad_invalidPresetStringFallsBackToDefault() {
        defaults.set("not-a-color", forKey: MatrixSettingsModel.Key.preset)
        XCTAssertEqual(MatrixSettingsModel.load(from: defaults).preset, MatrixSettingsModel.default.preset)
    }

    func testLoad_failureBoxDefaultsToFalseWhenMissing() {
        // UserDefaults.bool(forKey:) returns false when missing — make sure
        // that aligns with the documented default.
        XCTAssertFalse(MatrixSettingsModel.load(from: defaults).showFailureBox)
    }

    func testKey_stringsAreStable() {
        // Existing installs persist using these exact key strings. Changing
        // them silently resets every user on the next launch.
        XCTAssertEqual(MatrixSettingsModel.Key.mode,              "mode")
        XCTAssertEqual(MatrixSettingsModel.Key.preset,            "colorPreset")
        XCTAssertEqual(MatrixSettingsModel.Key.customColor,       "customColor")
        XCTAssertEqual(MatrixSettingsModel.Key.backgroundOpacity, "backgroundOpacity")
        XCTAssertEqual(MatrixSettingsModel.Key.showFailureBox,    "showFailureBox")
        XCTAssertEqual(MatrixSettingsModel.Key.hostPresence,      "hostPresence")
    }

    // MARK: Custom color override

    func testResolvedColor_returnsPresetWhenCustomNil() {
        let m = MatrixSettingsModel(mode: .matrix, preset: .amber, customColor: nil)
        XCTAssertEqual(m.resolvedColor, ColorPreset.amber.color)
    }

    func testResolvedColor_returnsCustomWhenSet() {
        let custom = RGBColor(red: 0.1, green: 0.2, blue: 0.3)
        let m = MatrixSettingsModel(mode: .matrix, preset: .green, customColor: custom)
        XCTAssertEqual(m.resolvedColor, custom)
        // Preset is still stored — switching back from Custom should restore it.
        XCTAssertEqual(m.preset, .green)
    }

    func testCustomColor_codableRoundTrip() throws {
        let original = MatrixSettingsModel(
            mode: .hex,
            preset: .cyan,
            customColor: RGBColor(red: 0.42, green: 0.83, blue: 0.16),
            showFailureBox: true)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(MatrixSettingsModel.self, from: data)
        XCTAssertEqual(decoded, original)
        XCTAssertEqual(decoded.customColor, original.customColor)
    }

    func testCustomColor_userDefaultsRoundTrip() {
        let custom = RGBColor(red: 0.42, green: 0.83, blue: 0.16)
        let original = MatrixSettingsModel(mode: .matrix, preset: .green,
                                           customColor: custom, showFailureBox: false)
        original.save(to: defaults)
        let loaded = MatrixSettingsModel.load(from: defaults)
        XCTAssertEqual(loaded.customColor, custom)
        XCTAssertEqual(loaded, original)
    }

    func testCustomColor_clearedOnSaveWhenNil() {
        // Save with a custom color, then save with nil — the second save must
        // remove the stored key so subsequent loads see nil.
        var m = MatrixSettingsModel(mode: .matrix, preset: .green,
                                    customColor: RGBColor(red: 0.5, green: 0.5, blue: 0.5))
        m.save(to: defaults)
        XCTAssertNotNil(defaults.data(forKey: MatrixSettingsModel.Key.customColor))

        m.customColor = nil
        m.save(to: defaults)
        XCTAssertNil(defaults.data(forKey: MatrixSettingsModel.Key.customColor))
        XCTAssertNil(MatrixSettingsModel.load(from: defaults).customColor)
    }

    func testCustomColor_corruptedDataFallsBackToNil() {
        defaults.set(Data([0x00, 0x01, 0x02]), forKey: MatrixSettingsModel.Key.customColor)
        XCTAssertNil(MatrixSettingsModel.load(from: defaults).customColor)
    }

    // MARK: Background opacity

    func testBackgroundOpacity_defaultIsOne() {
        XCTAssertEqual(MatrixSettingsModel.default.backgroundOpacity, 1.0)
    }

    func testBackgroundOpacity_missingKeyLoadsAsOne() {
        // No explicit save → no key in defaults → loader returns 1.0.
        XCTAssertEqual(MatrixSettingsModel.load(from: defaults).backgroundOpacity, 1.0)
    }

    func testBackgroundOpacity_roundTrip() {
        var m = MatrixSettingsModel()
        m.backgroundOpacity = 0.42
        m.save(to: defaults)
        XCTAssertEqual(MatrixSettingsModel.load(from: defaults).backgroundOpacity, 0.42)
    }

    func testBackgroundOpacity_zeroIsPreservedDistinctFromMissing() {
        // 0.0 is a meaningful user choice (fully transparent). The loader
        // must distinguish "key missing → default 1.0" from "explicitly 0.0"
        // so users who slide all the way down get what they picked.
        var m = MatrixSettingsModel()
        m.backgroundOpacity = 0.0
        m.save(to: defaults)
        XCTAssertEqual(MatrixSettingsModel.load(from: defaults).backgroundOpacity, 0.0)
    }

    func testBackgroundOpacity_outOfRangeIsClamped() {
        // A hand-edited plist or migration glitch shouldn't blow up the
        // renderer. Clamp on read to keep the public contract `[0, 1]`.
        defaults.set(-0.5, forKey: MatrixSettingsModel.Key.backgroundOpacity)
        XCTAssertEqual(MatrixSettingsModel.load(from: defaults).backgroundOpacity, 0.0)
        defaults.set(1.5, forKey: MatrixSettingsModel.Key.backgroundOpacity)
        XCTAssertEqual(MatrixSettingsModel.load(from: defaults).backgroundOpacity, 1.0)
    }

    func testBackgroundOpacity_codableRoundTrip() throws {
        var original = MatrixSettingsModel(mode: .matrix, preset: .green, showFailureBox: false)
        original.backgroundOpacity = 0.6
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(MatrixSettingsModel.self, from: data)
        XCTAssertEqual(decoded.backgroundOpacity, 0.6)
        XCTAssertEqual(decoded, original)
    }

    // MARK: macOS-only host presence (Dock vs menu bar)

    func testHostPresence_defaultIsDock() {
        XCTAssertEqual(MatrixSettingsModel.default.hostPresence, .dock)
    }

    func testHostPresence_missingKeyLoadsAsDock() {
        XCTAssertEqual(MatrixSettingsModel.load(from: defaults).hostPresence, .dock)
    }

    func testHostPresence_invalidStringFallsBackToDefault() {
        defaults.set("not-a-presence", forKey: MatrixSettingsModel.Key.hostPresence)
        XCTAssertEqual(MatrixSettingsModel.load(from: defaults).hostPresence, .dock)
    }

    func testHostPresence_userDefaultsRoundTripsAllValues() {
        for presence in HostPresence.allCases {
            var m = MatrixSettingsModel()
            m.hostPresence = presence
            m.save(to: defaults)
            XCTAssertEqual(MatrixSettingsModel.load(from: defaults).hostPresence, presence)
        }
    }

    func testHostPresence_codableRoundTrip() throws {
        for presence in HostPresence.allCases {
            var original = MatrixSettingsModel()
            original.hostPresence = presence
            let data = try JSONEncoder().encode(original)
            let decoded = try JSONDecoder().decode(MatrixSettingsModel.self, from: data)
            XCTAssertEqual(decoded.hostPresence, presence)
            XCTAssertEqual(decoded, original)
        }
    }

    func testHostPresence_rawValuesAreStable() {
        // Persisted via raw-value strings — changing them silently flips
        // every existing user back to the default on next launch.
        XCTAssertEqual(HostPresence.dock.rawValue,    "dock")
        XCTAssertEqual(HostPresence.menuBar.rawValue, "menuBar")
    }
}
