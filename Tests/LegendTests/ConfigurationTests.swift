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
    #expect(config.version == 2)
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
    config.version = 3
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
