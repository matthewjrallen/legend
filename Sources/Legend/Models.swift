import AppKit
import Carbon
import SwiftUI

enum TriggerKey: String, CaseIterable, Codable, Identifiable {
    case rightOption, leftOption, rightCommand, leftCommand, rightControl, leftControl, capsLock
    var id: Self { self }
    var title: String {
        switch self {
        case .rightOption: "Right Option"
        case .leftOption: "Left Option"
        case .rightCommand: "Right Command"
        case .leftCommand: "Left Command"
        case .rightControl: "Right Control"
        case .leftControl: "Left Control"
        case .capsLock: "Caps Lock"
        }
    }
    var code: UInt16 {
        switch self {
        case .rightOption: 61
        case .leftOption: 58
        case .rightCommand: 54
        case .leftCommand: 55
        case .rightControl: 62
        case .leftControl: 59
        case .capsLock: 57
        }
    }
}

enum TapBehavior: String, CaseIterable, Codable, Identifiable {
    case nothing, original, escape
    var id: Self { self }
    var title: String {
        switch self {
        case .nothing: "Do nothing"
        case .original: "Original modifier"
        case .escape: "Escape"
        }
    }
}

enum KeyboardLayout: String, CaseIterable, Codable, Identifiable {
    case ukISO, usANSI
    var id: Self { self }
    var title: String { self == .ukISO ? "UK ISO" : "US ANSI" }
    static func detected() -> Self {
        let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue()
        let identifier = source.flatMap { TISGetInputSourceProperty($0, kTISPropertyInputSourceID) }
            .map { Unmanaged<CFString>.fromOpaque($0).takeUnretainedValue() as String }
        return identifier?.localizedCaseInsensitiveContains("british") == true ? .ukISO : .usANSI
    }
}

enum IconKind: String, CaseIterable, Codable, Identifiable {
    case none, symbol, application, badged, image
    var id: Self { self }
    var title: String {
        switch self {
        case .none: "None"
        case .symbol: "SF Symbol"
        case .application: "Application"
        case .badged: "Application with badge"
        case .image: "Custom image"
        }
    }
}

enum IconStyle: String, CaseIterable, Codable, Identifiable {
    case original, monochrome, tint
    var id: Self { self }
    var title: String { rawValue.capitalized }
}

struct AppReference: Codable, Equatable {
    var bundleID: String?
    var name: String
    var path: String
}

struct KeyDecoration: Codable, Equatable {
    var label = ""
    var kind: IconKind = .none
    var symbol = ""
    var app: AppReference?
    var badge = ""
    var image: Data?
    var style: IconStyle = .original
    var tint = "587AF6"
    var isEmpty: Bool { label.isEmpty && kind == .none }
}

enum ModifierLayer: Int, CaseIterable, Codable, Identifiable {
    case command = 1, option, optionCommand, control, controlCommand, controlOption, controlOptionCommand
    case shift, shiftCommand, optionShift, optionShiftCommand, controlShift, controlShiftCommand
    case controlOptionShift, controlOptionShiftCommand, hyperkey

    var id: Self { self }
    var storageKey: String { self == .hyperkey ? "hyperkey" : String(rawValue) }
    var title: String {
        if self == .hyperkey { return "Hyperkey" }
        return [(4, "⌃"), (2, "⌥"), (8, "⇧"), (1, "⌘")]
            .filter { rawValue & $0.0 != 0 }.map(\.1).joined()
    }
    var accessibleName: String {
        if self == .hyperkey { return "Hyperkey" }
        return [(4, "Control"), (2, "Option"), (8, "Shift"), (1, "Command")]
            .filter { rawValue & $0.0 != 0 }.map(\.1).joined(separator: " + ")
    }
    static let editorOrder: [Self] = [.hyperkey] + allCases.filter { $0 != .hyperkey }.sorted {
        ($0.rawValue.nonzeroBitCount, $0.rawValue) < ($1.rawValue.nonzeroBitCount, $1.rawValue)
    }

    static func physical(flags: UInt64) -> Self? {
        let bits = [(1 << 20, 1), (1 << 19, 2), (1 << 18, 4), (1 << 17, 8)]
            .reduce(0) { $0 | (flags & UInt64($1.0) != 0 ? $1.1 : 0) }
        return Self(rawValue: bits)
    }
}

struct ShortcutLayer: Codable, Equatable {
    var enabled = false
    var holdDelay = 1.0
    var decorations: [String: KeyDecoration] = [:]
}

extension KeyDecoration {
    mutating func selectApplication(_ app: AppReference) {
        self.app = app
        if label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            label = String(app.name.prefix(64))
        }
    }
}

enum OverlayDisplay: String, CaseIterable, Codable, Identifiable {
    case pointer, main, active
    var id: Self { self }
    var title: String {
        switch self {
        case .pointer: "Screen with pointer"
        case .main: "Main display"
        case .active: "Active window’s display"
        }
    }
}

struct LegendConfiguration: Codable, Equatable {
    var version = 3
    var enabled = true
    var trigger: TriggerKey = .rightOption
    var includeShift = true
    var tapBehavior: TapBehavior = .nothing
    var overlayEnabled = true
    var layout: KeyboardLayout = .usANSI
    var layers: [String: ShortcutLayer] = Dictionary(uniqueKeysWithValues: ModifierLayer.allCases.map {
        ($0.storageKey, ShortcutLayer(enabled: $0 == .hyperkey))
    })
    var excludedApplications: [AppReference] = []
    subscript(layer: ModifierLayer) -> ShortcutLayer {
        get { layers[layer.storageKey] ?? ShortcutLayer(enabled: layer == .hyperkey) }
        set { layers[layer.storageKey] = newValue }
    }
    var decorations: [String: KeyDecoration] {
        get { self[.hyperkey].decorations }
        set { self[.hyperkey].decorations = newValue }
    }
    var holdDelay: Double {
        get { self[.hyperkey].holdDelay }
        set { self[.hyperkey].holdDelay = newValue }
    }
    func excludes(bundleID: String?, path: String?) -> Bool {
        excludedApplications.contains { app in
            if let id = app.bundleID { return id == bundleID }
            return app.path == path
        }
    }
    var menuBar = true
    var dock = true
    var overlayIconsOnly = false
    var showEmptyLabels = true
    var showFunctionRow = true
    var showNavigation = true
    var overlayScale = 1.0
    var overlayOpacity = 1.0
    var display: OverlayDisplay = .pointer
    var prerelease = false
    var recentSymbols: [String] = []
    var favoriteSymbols: [String] = []

    static let maxFileSize = 24 * 1_024 * 1_024
    static let maxImageSize = 192 * 1_024

    static func decode(_ data: Data) throws -> Self {
        guard data.count <= maxFileSize,
              var record = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let version = record["version"] as? Int, (1...3).contains(version)
        else { throw ConfigurationError.unsupported }
        if version == 1 {
            let previous = record["decorations"] as? [String: [String: String]] ?? [:]
            var migrated: [String: KeyDecoration] = [:]
            for (key, value) in previous {
                let id = KeyboardGeometry.key(forLegacyName: key)
                guard let id else { continue }
                let symbol = value["symbol"] ?? ""
                migrated[id] = KeyDecoration(label: value["label"] ?? "", kind: symbol.isEmpty ? .none : .symbol, symbol: symbol)
            }
            let encoder = JSONEncoder()
            record["decorations"] = try JSONSerialization.jsonObject(with: encoder.encode(migrated))
            record["version"] = 2
        }
        if version < 3 {
            let defaults = try JSONSerialization.jsonObject(with: JSONEncoder().encode(Self())) as? [String: Any] ?? [:]
            var layers = defaults["layers"] as? [String: Any] ?? [:]
            layers[ModifierLayer.hyperkey.storageKey] = [
                "enabled": true, "holdDelay": record.removeValue(forKey: "holdDelay") ?? 1.0,
                "decorations": record.removeValue(forKey: "decorations") ?? [:]
            ]
            record["layers"] = layers
            record["version"] = 3
            record = defaults.merging(record) { _, old in old }
        }
        let config = try JSONDecoder().decode(Self.self, from: JSONSerialization.data(withJSONObject: record))
        guard (0.65...1.25).contains(config.overlayScale),
              (0.55...1).contains(config.overlayOpacity),
              Set(config.layers.keys) == Set(ModifierLayer.allCases.map(\.storageKey)),
              config.excludedApplications.count <= 256,
              config.excludedApplications.allSatisfy(validApp),
              config.recentSymbols.count <= 30, config.favoriteSymbols.count <= 256,
              (config.recentSymbols + config.favoriteSymbols).allSatisfy({ $0.count <= 120 })
        else { throw ConfigurationError.invalid }
        for layer in config.layers.values {
            guard (0.25...3).contains(layer.holdDelay), layer.decorations.count <= KeyboardGeometry.allIDs.count
            else { throw ConfigurationError.invalid }
            for (id, item) in layer.decorations {
                guard KeyboardGeometry.allIDs.contains(id), item.label.count <= 64,
                      item.symbol.count <= 120, item.badge.count <= 120, item.tint.count <= 8,
                      item.app.map(validApp) ?? true
                else { throw ConfigurationError.invalid }
                if let image = item.image {
                    guard image.count <= maxImageSize, IconLibrary.isManagedImage(image) else {
                        throw ConfigurationError.invalid
                    }
                }
            }
        }
        return config
    }

    private static func validApp(_ app: AppReference) -> Bool {
        app.name.count <= 256 && app.path.count <= 4096 && (app.bundleID?.count ?? 0) <= 256
    }
}

enum ConfigurationError: LocalizedError {
    case unsupported, invalid, image
    var errorDescription: String? {
        switch self {
        case .unsupported: "This Legend configuration version or file size is unsupported."
        case .invalid: "The configuration contains invalid values."
        case .image: "Choose a readable image that can be saved as a small icon."
        }
    }
}

@MainActor final class LegendSettings: ObservableObject {
    @Published var config: LegendConfiguration {
        didSet { scheduleSave(); onChange?(oldValue, config) }
    }
    @Published var selectedKey: String?
    @Published var selectedLayer: ModifierLayer = .hyperkey
    @Published var status = "Starting…"
    @Published var accessibility = false
    @Published var inputMonitoring = false
    @Published var postEvents = false
    @Published var issue: String?
    @Published var tested = false
    @Published var loginEnabled = false
    @Published var loginNeedsApproval = false
    var onChange: ((LegendConfiguration, LegendConfiguration) -> Void)?
    private var pendingSave: DispatchWorkItem?
    private let url: URL
    private var preserveUnreadable = false
    private let defaults = UserDefaults.standard

    static var isTestingBuild: Bool { Bundle.main.object(forInfoDictionaryKey: "LegendTestingBuild") as? Bool == true }

    var needsOnboarding: Bool { !defaults.bool(forKey: "finishedOnboarding") }
    func finishOnboarding() { defaults.set(true, forKey: "finishedOnboarding") }

    init() {
        let testBuild = Self.isTestingBuild
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        url = support.appendingPathComponent(testBuild ? "Legend Testing/config.json" : "Legend/config.json")
        var initial = LegendConfiguration()
        initial.layout = .detected()
        if FileManager.default.fileExists(atPath: url.path) {
            do { initial = try Self.read(url) }
            catch {
                preserveUnreadable = true
                issue = error.localizedDescription + " The original settings file has been preserved."
            }
        }
        // A separate testing bundle reads a snapshot of the installed app's settings only once.
        else if testBuild, let original = try? Self.read(support.appendingPathComponent("Legend/config.json")) {
            initial = original
        }
        config = initial
    }

    static func read(_ url: URL) throws -> LegendConfiguration {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        return try LegendConfiguration.decode(handle.read(upToCount: LegendConfiguration.maxFileSize + 1) ?? Data())
    }

    static func write(_ config: LegendConfiguration, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(config)
        guard data.count <= LegendConfiguration.maxFileSize else { throw ConfigurationError.invalid }
        try data.write(to: url, options: .atomic)
    }

    func replace(with config: LegendConfiguration) throws {
        if preserveUnreadable {
            let backup = url.deletingLastPathComponent().appendingPathComponent("config-backup-\(UUID().uuidString).json")
            try FileManager.default.copyItem(at: url, to: backup)
            preserveUnreadable = false
        }
        self.config = config
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        let item = DispatchWorkItem { [weak self] in self?.save() }
        pendingSave = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: item)
    }

    func save() {
        pendingSave?.cancel()
        guard !preserveUnreadable else { return }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Self.write(config, to: url)
        } catch { issue = error.localizedDescription }
    }
}
