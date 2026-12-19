import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

enum SettingsPage: String, CaseIterable, Identifiable {
    case general = "General", hyperkey = "Hyperkey", keyboard = "Keyboard"
    case appearance = "Appearance", advanced = "Advanced", about = "About"
    var id: Self { self }
    var icon: String {
        switch self {
        case .general: "gearshape"
        case .hyperkey: "command"
        case .keyboard: "keyboard"
        case .appearance: "rectangle.on.rectangle"
        case .advanced: "slider.horizontal.3"
        case .about: "info.circle"
        }
    }
}

@MainActor private final class SettingsNavigation: ObservableObject {
    @Published var page: SettingsPage? = .keyboard
    @Published var onboarding: Bool
    @Published var symbolPicker: Bool = false
    @Published var pickingBadge = false
    @Published var reset = false
    @Published var extended = false
    @Published var copied: KeyDecoration?
    @Published var search = ""
    @Published var category = "All Symbols"

    init(onboarding: Bool) { self.onboarding = onboarding }
}

struct SettingsView: View {
    let controller: LegendController
    @ObservedObject var settings: LegendSettings
    @StateObject private var nav: SettingsNavigation

    init(controller: LegendController, settings: LegendSettings) {
        self.controller = controller
        self.settings = settings
        _nav = StateObject(wrappedValue: SettingsNavigation(onboarding: settings.needsOnboarding))
    }

    var body: some View {
        NavigationSplitView {
            List(SettingsPage.allCases, selection: $nav.page) { page in
                Label(page.rawValue, systemImage: page.icon).tag(page)
            }
            .listStyle(.sidebar)
            .safeAreaInset(edge: .top, spacing: 0) { sidebarTitle }
            .safeAreaInset(edge: .bottom, spacing: 0) { sidebarStatus }
            .navigationSplitViewColumnWidth(min: 157, ideal: 170, max: 210)
        } detail: {
            VStack(spacing: 0) {
                pageHeader
                Divider()
                detail
            }
        }
        .sheet(isPresented: $nav.onboarding) { onboarding }
        .sheet(isPresented: $nav.symbolPicker) { symbolPicker }
        .alert("Reset decorations in this layer?", isPresented: $nav.reset) {
            Button("Reset Layer", role: .destructive) {
                settings.config[settings.selectedLayer].decorations.removeAll()
                nav.copied = nil
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Legend", isPresented: Binding(get: { settings.issue != nil }, set: { if !$0 { settings.issue = nil } })) {
            Button("OK") { settings.issue = nil }
        } message: { Text(settings.issue ?? "") }
    }

    private var sidebarTitle: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 34, height: 34)
                .accessibilityHidden(true)
            Text("Legend").font(.system(size: 17, weight: .semibold))
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 24)
        .padding(.bottom, 14)
    }

    private var sidebarStatus: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Circle().fill(settings.status == "Hyperkey is active" ? Color.green : Color.secondary.opacity(0.65))
                .frame(width: 6, height: 6).accessibilityHidden(true)
            Text(settings.status).font(.caption).foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(15)
    }

    private var pageHeader: some View {
        HStack {
            Text((nav.page ?? .keyboard).rawValue).font(.system(size: 27, weight: .semibold))
            Spacer()
            if (nav.page ?? .keyboard) == .keyboard || nav.page == .appearance { previewButton }
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 14)
    }

    private var previewButton: some View {
        Button { controller.overlay.show(layer: settings.selectedLayer, preview: true) } label: { Label("Preview Overlay", systemImage: "rectangle.inset.filled") }
    }

    @ViewBuilder private var detail: some View {
        switch nav.page ?? .keyboard {
        case .general: general
        case .hyperkey: hyperkey
        case .keyboard: keyboard
        case .appearance: appearance
        case .advanced: advanced
        case .about: about
        }
    }

    private var general: some View {
        Form {
            Section("Startup") {
                Toggle("Enable Legend", isOn: $settings.config.enabled)
                Toggle("Launch at login", isOn: Binding(get: { settings.loginEnabled }, set: controller.setLogin))
                    .disabled(LegendSettings.isTestingBuild)
                if settings.loginNeedsApproval { Button("Open Login Items Settings", action: SMAppService.openSystemSettingsLoginItems) }
            }
            Section("Visibility") {
                Toggle("Show menu bar icon", isOn: $settings.config.menuBar)
                Toggle("Show Dock icon", isOn: $settings.config.dock)
                Text("To reopen Settings with both icons hidden, open Legend from Spotlight, Alfred, or Applications.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section("Keyboard overlay") {
                Toggle("Show larger icons in the overlay", isOn: $settings.config.overlayIconsOnly)
                Text("Hyperkey: hold Shift to reveal action labels. Standard layers always show labels and icons together.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private var hyperkey: some View {
        Form {
            Section("Trigger") {
                triggerPicker
                Toggle("Include Shift", isOn: $settings.config.includeShift)
                Picker("On tap", selection: $settings.config.tapBehavior) {
                    ForEach(TapBehavior.allCases.filter { $0 != .original || settings.config.trigger != .capsLock }) {
                        Text($0.title).tag($0)
                    }
                }
                if settings.config.trigger == .capsLock {
                    Text("Caps Lock uses Input Monitoring to detect the physical hold. Test the built-in keyboard and any external keyboards you use.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Button(controller.hyper.isPaused ? "Resume Hyperkey" : "Pause Hyperkey", action: controller.hyper.togglePause)
                LabeledContent("Status", value: settings.status)
            }
            Section("Permissions") { permissions }
            Section("Other remappers") {
                let found = controller.runningRemappers
                Text(found.isEmpty ? "Pause Hyperkey or Karabiner-Elements if they remap the same key." :
                        "Possible conflict: \(found.joined(separator: ", ")). Pause overlapping rules before testing Legend.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private var triggerPicker: some View {
        Picker("Trigger key", selection: $settings.config.trigger) {
            ForEach(TriggerKey.allCases) { Text($0.title).tag($0) }
        }
        .onChange(of: settings.config.trigger) { _, value in
            if value == .capsLock && settings.config.tapBehavior == .original { settings.config.tapBehavior = .nothing }
        }
    }

    @ViewBuilder private var permissions: some View {
        LabeledContent("Accessibility") {
            if settings.accessibility && settings.postEvents { Label("Granted", systemImage: "checkmark.circle") }
            else { Button("Open Accessibility", action: controller.hyper.requestAccessibility) }
        }
        if settings.accessibility && !settings.postEvents {
            Button("Request Event Posting Access", action: controller.hyper.requestPosting)
        }
        if settings.config.trigger == .capsLock {
            LabeledContent("Input Monitoring") {
                if settings.inputMonitoring { Label("Granted", systemImage: "checkmark.circle") }
                else { Button("Open Input Monitoring", action: controller.hyper.requestInputMonitoring) }
            }
        }
        Button("Refresh Status", action: controller.hyper.refresh)
    }

    private var keyboard: some View {
        GeometryReader { proxy in
            VStack(alignment: .leading, spacing: 15) {
                HStack(spacing: 12) {
                    Picker("Layout", selection: $settings.config.layout) {
                        ForEach(KeyboardLayout.allCases) { Text($0.title).tag($0) }
                    }
                    .fixedSize()
                    Spacer()
                    Button("Reset Layer…") { nav.reset = true }.disabled(settings.config[settings.selectedLayer].decorations.isEmpty)
                }
                HStack(spacing: 12) {
                    Picker("Layer", selection: $settings.selectedLayer) {
                        ForEach(ModifierLayer.editorOrder) { layer in
                            Text(layer.title).accessibilityLabel(layer.accessibleName).tag(layer)
                        }
                    }
                    .fixedSize()
                    Toggle("Enabled", isOn: $settings.config[settings.selectedLayer].enabled)
                        .toggleStyle(.switch)
                    Spacer()
                    Text("Hold delay").foregroundStyle(.secondary)
                    Slider(value: $settings.config[settings.selectedLayer].holdDelay, in: 0.25...3, step: 0.05) {
                        Text("Hold delay after the second press")
                    }.labelsHidden().frame(width: 100)
                    Text(settings.config[settings.selectedLayer].holdDelay.formatted(.number.precision(.fractionLength(2))) + " s")
                        .monospacedDigit().foregroundStyle(.secondary)
                }
                .onChange(of: settings.selectedLayer) { _, _ in settings.selectedKey = nil }
                let unit = min(56, KeyboardView.unit(fitting: proxy.size.width - 76,
                                                     config: settings.config, showsNavigation: true))
                ScrollView {
                    VStack(alignment: .leading, spacing: 15) {
                        KeyboardView(config: settings.config, layer: settings.selectedLayer, selected: settings.selectedKey, unit: unit) {
                            settings.selectedKey = $0.id
                        }
                        .padding(12)
                        .modifier(KeyboardDeck())
                        .frame(maxWidth: .infinity)

                        DisclosureGroup("Extended keys", isExpanded: $nav.extended) {
                            KeyboardView(config: settings.config, layer: settings.selectedLayer, selected: settings.selectedKey, unit: unit,
                                         onlyExtended: true) { settings.selectedKey = $0.id }
                                .padding(12)
                                .modifier(KeyboardDeck())
                                .padding(.top, 8)
                        }
                    }
                    .padding(.trailing, 6)
                }
                .frame(maxHeight: .infinity)

                if let key = selectedKey {
                    inspector(key)
                } else {
                    Label("Select a key to edit its label and icon.", systemImage: "cursorarrow.click")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(.quaternary.opacity(0.34), in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding(22)
        }
    }

    private var selectedKey: LegendKey? {
        guard let id = settings.selectedKey else { return nil }
        let layoutKeys = KeyboardGeometry.main(settings.config.layout).flatMap { $0 }
        return (layoutKeys + KeyboardGeometry.allKeys).first { $0.id == id }
    }

    private func binding<Value>(_ id: String, _ path: WritableKeyPath<KeyDecoration, Value>) -> Binding<Value> {
        Binding {
            (settings.config[settings.selectedLayer].decorations[id] ?? KeyDecoration())[keyPath: path]
        } set: { value in
            var item = settings.config[settings.selectedLayer].decorations[id] ?? KeyDecoration()
            item[keyPath: path] = value
            if item.isEmpty { settings.config[settings.selectedLayer].decorations.removeValue(forKey: id) }
            else { settings.config[settings.selectedLayer].decorations[id] = item }
        }
    }

    private func inspector(_ key: LegendKey) -> some View {
        let item = settings.config[settings.selectedLayer].decorations[key.id] ?? KeyDecoration()
        return VStack(alignment: .leading, spacing: 13) {
            HStack {
                Label(key.name, systemImage: "keyboard").font(.headline)
                Spacer()
                Button("Copy Decoration") { nav.copied = item }.disabled(item.isEmpty)
                Button("Paste Decoration") {
                    if let copied = nav.copied { settings.config[settings.selectedLayer].decorations[key.id] = copied }
                }.disabled(nav.copied == nil)
                Button("Clear", role: .destructive) { settings.config[settings.selectedLayer].decorations.removeValue(forKey: key.id) }
                    .disabled(item.isEmpty)
            }
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
                GridRow {
                    Text("Label").foregroundStyle(.secondary)
                    TextField("Example: Screenshot", text: Binding(
                        get: { item.label }, set: { binding(key.id, \.label).wrappedValue = String($0.prefix(64)) }
                    )).textFieldStyle(.roundedBorder)
                }
                GridRow {
                    Text("Icon").foregroundStyle(.secondary)
                    Picker("Icon type", selection: binding(key.id, \.kind)) {
                        ForEach(IconKind.allCases) { Text($0.title).tag($0) }
                    }.labelsHidden().fixedSize()
                }
                if item.kind != .none {
                    GridRow {
                        DecorationIcon(item: item, size: 36)
                        HStack {
                            if item.kind == .application || item.kind == .badged {
                                Button(item.app?.name ?? "Choose Application…") { chooseApp(key.id) }
                            }
                            if item.kind == .symbol || item.kind == .badged {
                                let badge = item.kind == .badged
                                let current = badge ? item.badge : item.symbol
                                Button(current.isEmpty ? (badge ? "Choose Badge…" : "Choose Symbol…") : current) {
                                    nav.pickingBadge = badge
                                    nav.search = ""
                                    nav.category = "All Symbols"
                                    nav.symbolPicker = true
                                }
                            }
                            if item.kind == .image {
                                Button(item.image == nil ? "Import Image…" : "Replace Image…") { chooseImage(key.id) }
                            }
                            Spacer()
                        }
                    }
                    GridRow {
                        Text("Colour").foregroundStyle(.secondary)
                        HStack {
                            Picker("Icon colour", selection: binding(key.id, \.style)) {
                                ForEach(IconStyle.allCases) { Text($0.title).tag($0) }
                            }.labelsHidden().fixedSize()
                            if item.style == .tint {
                                ColorPicker("Tint", selection: Binding(get: { IconLibrary.color(item.tint) },
                                                                       set: { binding(key.id, \.tint).wrappedValue = IconLibrary.hex($0) }),
                                            supportsOpacity: false).labelsHidden()
                            }
                            Spacer()
                        }
                    }
                }
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.34), in: RoundedRectangle(cornerRadius: 13))
    }

    private func chooseApp(_ id: String) {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        panel.treatsFilePackagesAsDirectories = false
        guard panel.runModal() == .OK, let url = panel.url, let app = IconLibrary.app(at: url) else { return }
        var item = settings.config[settings.selectedLayer].decorations[id] ?? KeyDecoration()
        item.selectApplication(app)
        settings.config[settings.selectedLayer].decorations[id] = item
    }

    private func chooseImage(_ id: String) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { binding(id, \.image).wrappedValue = try IconLibrary.makeManagedImage(url) }
        catch { settings.issue = error.localizedDescription }
    }

    private var symbolPicker: some View {
        let groups = IconLibrary.availableGroups
        let categories = ["All Symbols", "Recently Used", "Favourites"] + groups.map(\.name)
        let favorites = settings.config.favoriteSymbols
        let recent = settings.config.recentSymbols
        let query = nav.search.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches: [String]
        switch nav.category {
        case "Recently Used": matches = recent.filter { IconLibrary.isSymbol($0) && (query.isEmpty || $0.localizedCaseInsensitiveContains(query)) }
        case "Favourites": matches = favorites.filter { IconLibrary.isSymbol($0) && (query.isEmpty || $0.localizedCaseInsensitiveContains(query)) }
        default:
            let source = groups.filter { nav.category == "All Symbols" || $0.name == nav.category }
            let raw = source.flatMap { group in
                let keywords = group.name + " " + group.terms
                return group.symbols.filter { name in
                    query.split(whereSeparator: \.isWhitespace).allSatisfy { part in
                        (name + " " + keywords).localizedCaseInsensitiveContains(String(part))
                    }
                }
            }
            var seen = Set<String>()
            matches = raw.filter { seen.insert($0).inserted }
        }
        return VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text(nav.pickingBadge ? "Choose a Badge" : "Choose an SF Symbol").font(.title2.weight(.semibold))
                Spacer()
                Button("Done") { nav.symbolPicker = false }.keyboardShortcut(.cancelAction)
            }
            HStack {
                TextField("Search symbols", text: $nav.search).textFieldStyle(.roundedBorder)
                Picker("Category", selection: $nav.category) { ForEach(categories, id: \.self) { Text($0).tag($0) } }
                    .labelsHidden().fixedSize()
            }
            if matches.isEmpty {
                ContentUnavailableView("No symbols found", systemImage: "magnifyingglass").frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], spacing: 8) {
                        ForEach(matches, id: \.self) { name in symbolTile(name, favorite: favorites.contains(name)) }
                    }.padding(3)
                    if nav.category == "All Symbols", !query.isEmpty, !matches.contains(query), IconLibrary.isSymbol(query) {
                        Button("Use \(query)") { selectSymbol(query) }.padding(6)
                    }
                }.frame(maxHeight: .infinity)
            }
            if matches.isEmpty, !query.isEmpty, IconLibrary.isSymbol(query) {
                Button("Use \(query)") { selectSymbol(query) }
            }
            Text("Right-click a symbol to add or remove it from Favourites.").font(.caption).foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(width: 650, height: 510)
    }

    private func symbolTile(_ name: String, favorite: Bool) -> some View {
        Button { selectSymbol(name) } label: {
            VStack(spacing: 6) {
                Image(systemName: name).font(.system(size: 20, weight: .medium))
                Text(name).font(.system(size: 9)).lineLimit(1).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity).frame(height: 61)
            .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
            .overlay(alignment: .topTrailing) {
                if favorite { Image(systemName: "star.fill").font(.system(size: 8)).foregroundStyle(.yellow).padding(5) }
            }
        }
        .buttonStyle(.plain)
        .help(name)
        .contextMenu {
            Button(favorite ? "Remove from Favourites" : "Add to Favourites") {
                if favorite { settings.config.favoriteSymbols.removeAll { $0 == name } }
                else if settings.config.favoriteSymbols.count < 256 { settings.config.favoriteSymbols.append(name) }
            }
        }
    }

    private func selectSymbol(_ name: String) {
        if let id = settings.selectedKey {
            binding(id, nav.pickingBadge ? \.badge : \.symbol).wrappedValue = name
            let recent = settings.config.recentSymbols.filter { $0 != name }
            settings.config.recentSymbols = Array(([name] + recent).prefix(30))
        }
        nav.symbolPicker = false
    }

    private var appearance: some View {
        Form {
            Section("Overlay") {
                Toggle("Show visual overlay", isOn: $settings.config.overlayEnabled)
                Text("Tap the modifier or chord, then quickly press it again and hold. Set hold delays and enable individual layers in Keyboard.")
                    .font(.callout).foregroundStyle(.secondary)
                slider("Key height", $settings.config.overlayScale, range: 0.65...1.25)
                slider("Opacity", $settings.config.overlayOpacity, range: 0.55...1)
                Picker("Display", selection: $settings.config.display) {
                    ForEach(OverlayDisplay.allCases) { Text($0.title).tag($0) }
                }
            }
            Section("Excluded applications") {
                ForEach(settings.config.excludedApplications.indices, id: \.self) { index in
                    let app = settings.config.excludedApplications[index]
                    HStack {
                        Label {
                            Text(app.name)
                        } icon: {
                            if let icon = IconLibrary.appIcon(app) {
                                Image(nsImage: icon).resizable().frame(width: 22, height: 22)
                            } else { Image(systemName: "app") }
                        }
                        Spacer()
                        Button(role: .destructive) {
                            settings.config.excludedApplications.remove(at: index)
                        } label: { Image(systemName: "minus.circle") }
                        .help("Remove exclusion for \(app.name)")
                        .buttonStyle(.borderless)
                    }
                }
                Button("Add Application…") { chooseExcludedApplication() }
                    .disabled(settings.config.excludedApplications.count >= 256)
                Text("Legend will not show an overlay when these apps are in front. Hyperkey remapping and other shortcuts continue working.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section("Keyboard sections") {
                Toggle("Show unconfigured key labels", isOn: $settings.config.showEmptyLabels)
                Toggle("Show function row", isOn: $settings.config.showFunctionRow)
                Toggle("Show navigation and arrow keys", isOn: $settings.config.showNavigation)
            }
        }.formStyle(.grouped)
    }

    private func chooseExcludedApplication() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        panel.treatsFilePackagesAsDirectories = false
        guard panel.runModal() == .OK, let url = panel.url, let app = IconLibrary.app(at: url),
              !settings.config.excludes(bundleID: app.bundleID, path: app.path) else { return }
        settings.config.excludedApplications.append(app)
    }

    private func slider(_ title: String, _ value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        LabeledContent(title) {
            Slider(value: value, in: range, step: 0.05) { Text(title) }.labelsHidden().frame(width: 160)
            Text(value.wrappedValue.formatted(.percent.precision(.fractionLength(0))))
                .monospacedDigit().foregroundStyle(.secondary)
        }
    }

    private var advanced: some View {
        Form {
            Section("Configuration") {
                Button("Import Configuration…", action: controller.importConfig)
                Button("Export Configuration…", action: controller.exportConfig)
            }
            Section("Diagnostics") {
                LabeledContent("Remapping", value: settings.status)
                LabeledContent("macOS", value: ProcessInfo.processInfo.operatingSystemVersionString)
                LabeledContent("Decorated keys", value: settings.config.layers.values.reduce(0) { $0 + $1.decorations.count }.formatted())
                permissions
                Text("Secure Input can pause remapping. If the trigger stops working, close any secure entry field, refresh the status, and check for another remapper using the same key.")
                    .foregroundStyle(.secondary)
                Button("Show Setup Guide") { nav.onboarding = true }
            }
        }.formStyle(.grouped)
    }

    private var about: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 74, height: 74)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Legend").font(.largeTitle.weight(.semibold))
                        Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0")")
                            .foregroundStyle(.secondary)
                    }
                }
                Text("System-wide Hyperkey and a visual reference for the shortcuts you use.")
            }
            Section("Updates") {
                Picker("Update channel", selection: $settings.config.prerelease) {
                    Text("Stable").tag(false)
                    Text("Pre-release").tag(true)
                }
                Button("Check for Updates…", action: controller.checkForUpdates)
                    .disabled(LegendSettings.isTestingBuild)
                if LegendSettings.isTestingBuild {
                    Text("Testing build — separate settings and no automatic updates.")
                        .foregroundStyle(.secondary)
                }
            }
            Section("Project") {
                Link("GitHub Repository", destination: URL(string: "https://github.com/matthewjrallen/legend")!)
                Link("MIT Licence", destination: URL(string: "https://github.com/matthewjrallen/legend/blob/main/LICENSE")!)
                Text("Automatic updates use Sparkle. The editor’s interaction was inspired by KeyGhost.")
                    .foregroundStyle(.secondary)
            }
        }.formStyle(.grouped)
    }

    private var onboarding: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 13) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Set up Legend").font(.title.weight(.semibold))
                    Text("Choose a trigger and try your visual keyboard.").foregroundStyle(.secondary)
                }
            }
            Form {
                triggerPicker
                permissions
                LabeledContent("Test Hyperkey") {
                    if settings.tested { Label("Trigger detected", systemImage: "checkmark.circle").foregroundStyle(.green) }
                    else { Text("Hold the trigger and press a key.").foregroundStyle(.secondary) }
                }
                previewButton
                Toggle("Launch at login", isOn: Binding(get: { settings.loginEnabled }, set: controller.setLogin))
                    .disabled(LegendSettings.isTestingBuild)
            }
            Text("You can reopen Legend from Spotlight, Alfred, or Applications after hiding both icons.")
                .font(.callout).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Set Up Later") { nav.onboarding = false }.keyboardShortcut(.cancelAction)
                Button("Done") { settings.finishOnboarding(); nav.onboarding = false }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 540)
    }
}
