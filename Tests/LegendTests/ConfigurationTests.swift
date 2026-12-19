import Foundation
import Testing
@testable import Legend

@Test func configurationRoundTrips() throws {
    var config = LegendConfiguration()
    config.trigger = .capsLock
    config.layout = .ukISO
    config.display = .active
    config.overlayIconsOnly = true
    config.decorations["18"] = KeyDecoration(label: "Capture", kind: .badged,
        app: AppReference(bundleID: "com.example.capture", name: "Capture", path: "/Applications/Capture.app"),
        badge: "camera", style: .tint, tint: "38CA9A")
    config.decorations["19"] = KeyDecoration(kind: .symbol, symbol: "video")
    #expect(try LegendConfiguration.decode(JSONEncoder().encode(config)) == config)
}

@Test func earlierConfigurationMigrates() throws {
    let data = Data("""
        {"version":1,"trigger":"rightOption","layout":"ukISO","decorations":{"1":{"label":"Capture","symbol":"camera","tint":""}}}
        """.utf8)
    let config = try LegendConfiguration.decode(data)
    #expect(config.version == 3)
    #expect(config.decorations["18"]?.kind == .symbol)
    #expect(config.decorations["18"]?.label == "Capture")
    #expect(config.holdDelay == 1.0)
}

@Test func configurationWithoutIconOnlyPreferenceKeepsExistingSettings() throws {
    var previous = LegendConfiguration()
    previous.layout = .ukISO
    previous.decorations["18"] = KeyDecoration(label: "Capture", kind: .symbol, symbol: "camera")

    let encoded = try JSONEncoder().encode(previous)
    var legacy = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    legacy["version"] = 2
    legacy.removeValue(forKey: "layers")
    legacy.removeValue(forKey: "excludedApplications")
    legacy["decorations"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(previous.decorations))
    legacy["holdDelay"] = previous.holdDelay
    legacy.removeValue(forKey: "overlayIconsOnly")

    let restored = try LegendConfiguration.decode(JSONSerialization.data(withJSONObject: legacy))
    #expect(restored == previous)
    #expect(!restored.overlayIconsOnly)
}

@Test func rejectsOutOfBoundsConfiguration() throws {
    var config = LegendConfiguration()
    config.holdDelay = 0.1
    #expect(throws: ConfigurationError.self) {
        try LegendConfiguration.decode(JSONEncoder().encode(config))
    }
    config.holdDelay = 1.0
    config.decorations["18"] = KeyDecoration(kind: .image, image: Data([1, 2, 3]))
    #expect(throws: ConfigurationError.self) {
        try LegendConfiguration.decode(JSONEncoder().encode(config))
    }
    config.version = 4
    #expect(throws: ConfigurationError.self) {
        try LegendConfiguration.decode(JSONEncoder().encode(config))
    }
}

@Test func keyboardLayoutsHaveUniquePhysicalKeys() {
    for layout in KeyboardLayout.allCases {
        let keys = KeyboardGeometry.main(layout).flatMap { $0 }.filter { $0.id != "-1" }.map(\.id)
        #expect(Set(keys).count == keys.count)
    }
    #expect(!KeyboardGeometry.main(.usANSI).flatMap { $0 }.contains { $0.id == "10" })
    #expect(KeyboardGeometry.main(.ukISO).flatMap { $0 }.contains { $0.id == "10" })
}

@Test func versionTwoMigratesFullHyperkeyConfiguration() throws {
    var previous = LegendConfiguration()
    previous.overlayIconsOnly = true
    previous.dock = false
    previous.menuBar = false
    previous.holdDelay = 2.35
    previous.decorations["18"] = KeyDecoration(label: "Screenshot", kind: .badged,
        app: AppReference(bundleID: "com.example.capture", name: "Shotbolt", path: "/Applications/Shotbolt.app"), badge: "camera")
    previous.decorations["19"] = KeyDecoration(label: "Screen Recording", kind: .symbol, symbol: "video")
    var record = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(previous)) as? [String: Any])
    record["version"] = 2
    record.removeValue(forKey: "layers")
    record.removeValue(forKey: "excludedApplications")
    record["decorations"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(previous.decorations))
    record["holdDelay"] = previous.holdDelay
    let restored = try LegendConfiguration.decode(JSONSerialization.data(withJSONObject: record))
    #expect(restored == previous)
    #expect(restored[.hyperkey].enabled)
    #expect(ModifierLayer.allCases.filter { $0 != .hyperkey }.allSatisfy { !restored[$0].enabled && restored[$0].decorations.isEmpty })
}

@Test func independentExampleLayersPersist() throws {
    var config = LegendConfiguration()
    for (layer, key, label) in [
        (ModifierLayer.command, "49", "Alfred"), (.shiftCommand, "9", "Pastry"),
        (.option, "49", "Siri"), (.optionShift, "49", "Siri Screenshot"),
        (.optionCommand, "49", "ChatGPT"), (.hyperkey, "18", "Screenshot"),
        (.hyperkey, "19", "Screen Recording")
    ] {
        config[layer].enabled = true
        config[layer].holdDelay = Double(layer.rawValue % 3 + 1)
        config[layer].decorations[key] = KeyDecoration(label: label)
    }
    config.excludedApplications = [.init(bundleID: "com.example.excluded", name: "Excluded", path: "/Applications/Excluded.app")]
    let restored = try LegendConfiguration.decode(JSONEncoder().encode(config))
    #expect(restored == config)
    #expect(restored[.command].decorations["49"]?.label == "Alfred")
    #expect(restored[.option].decorations["49"]?.label == "Siri")
    #expect(restored[.optionCommand].decorations["49"]?.label == "ChatGPT")
    #expect(restored.excludes(bundleID: "com.example.excluded", path: "/moved/Excluded.app"))
    #expect(!restored.excludes(bundleID: "com.example.other", path: "/Applications/Excluded.app"))
}

@Test func invalidLayerConfigurationRejected() throws {
    var config = LegendConfiguration()
    config[.option].holdDelay = 0.1
    #expect(throws: ConfigurationError.self) { try LegendConfiguration.decode(JSONEncoder().encode(config)) }
    config[.option].holdDelay = 1
    config[.control].decorations["unknown"] = KeyDecoration(label: "Invalid")
    #expect(throws: ConfigurationError.self) { try LegendConfiguration.decode(JSONEncoder().encode(config)) }
    config[.control].decorations = [:]
    config.layers["unknown"] = ShortcutLayer()
    #expect(throws: ConfigurationError.self) { try LegendConfiguration.decode(JSONEncoder().encode(config)) }
}

@Test func applicationSelectionFillsOnlyBlankLabels() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let appURL = directory.appendingPathComponent("Different Filename.app")
    let contents = appURL.appendingPathComponent("Contents")
    try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
    let info = ["CFBundleIdentifier": "com.example.legendtest", "CFBundleName": "Bundle Name",
                "CFBundleDisplayName": "Display Name", "CFBundlePackageType": "APPL"]
    try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        .write(to: contents.appendingPathComponent("Info.plist"))
    let app = try #require(IconLibrary.app(at: appURL))
    #expect(app.name == "Display Name")
    var item = KeyDecoration(label: "  \n ", kind: .application)
    item.selectApplication(app)
    #expect(item.label == "Display Name")
    item.label = "My custom label"
    item.selectApplication(app)
    #expect(item.label == "My custom label")
    item.label = ""
    item.kind = .badged
    item.selectApplication(app)
    #expect(item.label == "Display Name")
    item.label = ""
    item.symbol = "camera"
    item.kind = .symbol
    #expect(item.label.isEmpty)
    item.kind = .image
    #expect(item.label.isEmpty)
}

@MainActor @Test func configurationFileRoundTrip() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("config.json")
    var config = LegendConfiguration()
    config[.command].enabled = true
    config[.command].decorations["49"] = KeyDecoration(label: "Alfred")
    try LegendSettings.write(config, to: url)
    #expect(try LegendSettings.read(url) == config)
    config[.option].decorations["49"] = KeyDecoration(label: "Siri")
    try LegendSettings.write(config, to: url)
    #expect(try LegendSettings.read(url) == config)
}
