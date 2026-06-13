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
        XCTAssertFalse(m.randomColor)
        XCTAssertTrue(m.syncRandomAcrossDisplays)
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
        XCTAssertEqual(MatrixSettingsModel.Key.randomColor,       "randomColor")
        XCTAssertEqual(MatrixSettingsModel.Key.syncRandomAcrossDisplays, "syncRandomAcrossDisplays")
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

    func testCustomColor_outOfRangeComponentsAreClampedOnLoad() {
        // A hand-edited / hostile plist can carry components far outside
        // [0, 1] (JSON can't encode NaN, but 1e308 and negatives are fair
        // game). The loader must clamp rather than let them flow into
        // NSColor / CGColor conversions.
        let hostile = #"{"red":1e308,"green":-42,"blue":0.5,"alpha":2}"#
        defaults.set(Data(hostile.utf8), forKey: MatrixSettingsModel.Key.customColor)
        let loaded = MatrixSettingsModel.load(from: defaults).customColor
        XCTAssertEqual(loaded, RGBColor(red: 1, green: 0, blue: 0.5, alpha: 1))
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

    // MARK: Random color (per-launch random preset)

    func testRandomColor_defaultIsFalse() {
        XCTAssertFalse(MatrixSettingsModel.default.randomColor)
    }

    func testRandomColor_missingKeyLoadsAsFalse() {
        XCTAssertFalse(MatrixSettingsModel.load(from: defaults).randomColor)
    }

    func testRandomColor_userDefaultsRoundTrip() {
        var m = MatrixSettingsModel()
        m.randomColor = true
        m.save(to: defaults)
        XCTAssertTrue(MatrixSettingsModel.load(from: defaults).randomColor)
    }

    func testRandomColor_codableRoundTrip() throws {
        var original = MatrixSettingsModel(mode: .matrix, preset: .green)
        original.randomColor = true
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(MatrixSettingsModel.self, from: data)
        XCTAssertTrue(decoded.randomColor)
        XCTAssertEqual(decoded, original)
    }

    func testLaunchColor_returnsResolvedColorWhenNotRandom() {
        let m = MatrixSettingsModel(mode: .matrix, preset: .amber, randomColor: false)
        XCTAssertEqual(m.launchColor(), m.resolvedColor)
    }

    func testLaunchColor_whenRandomPicksFromPresetPalette() {
        // No custom color set → the pool is exactly the preset palette.
        let m = MatrixSettingsModel(mode: .matrix, preset: .green, randomColor: true)
        let palette = ColorPreset.allCases.map(\.color)
        // Sample enough times to exercise the randomness without flaking.
        for _ in 0..<200 {
            XCTAssertTrue(palette.contains(m.launchColor()))
        }
    }

    func testLaunchColor_whenRandomIncludesCustomColorInPool() {
        // A custom color, set while random is on, is eligible to be picked.
        let custom = RGBColor(red: 0.13, green: 0.71, blue: 0.42)
        let m = MatrixSettingsModel(mode: .matrix, preset: .green,
                                    customColor: custom, randomColor: true)
        let pool = ColorPreset.allCases.map(\.color) + [custom]
        var sawCustom = false
        for _ in 0..<500 {
            let c = m.launchColor()
            XCTAssertTrue(pool.contains(c))
            if c == custom { sawCustom = true }
        }
        // With 9 pool members and 500 draws, missing one is ~vanishingly
        // unlikely (≈ (8/9)^500). Guards that custom is actually in the pool.
        XCTAssertTrue(sawCustom)
    }

    func testLaunchColor_neverPersistsTheRolledChoice() {
        // Resolving a launch color must not mutate or save anything: preset
        // and customColor stay put so toggling random off restores them.
        let m = MatrixSettingsModel(mode: .matrix, preset: .cyan, randomColor: true)
        m.save(to: defaults)
        _ = m.launchColor()
        let reloaded = MatrixSettingsModel.load(from: defaults)
        XCTAssertEqual(reloaded.preset, .cyan)
        XCTAssertNil(reloaded.customColor)
        XCTAssertTrue(reloaded.randomColor)
    }

    // MARK: Sync random color across displays

    func testSyncRandomAcrossDisplays_defaultIsTrue() {
        XCTAssertTrue(MatrixSettingsModel.default.syncRandomAcrossDisplays)
    }

    func testSyncRandomAcrossDisplays_missingKeyLoadsAsTrue() {
        // Defaults to true, and bool(forKey:) would wrongly read missing as
        // false — the loader must use the object-presence check.
        XCTAssertTrue(MatrixSettingsModel.load(from: defaults).syncRandomAcrossDisplays)
    }

    func testSyncRandomAcrossDisplays_userDefaultsRoundTripsFalse() {
        var m = MatrixSettingsModel()
        m.syncRandomAcrossDisplays = false
        m.save(to: defaults)
        XCTAssertFalse(MatrixSettingsModel.load(from: defaults).syncRandomAcrossDisplays)
    }

    func testSyncRandomAcrossDisplays_codableRoundTrip() throws {
        var original = MatrixSettingsModel()
        original.syncRandomAcrossDisplays = false
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(MatrixSettingsModel.self, from: data)
        XCTAssertFalse(decoded.syncRandomAcrossDisplays)
        XCTAssertEqual(decoded, original)
    }
}
