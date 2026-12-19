import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers
#if canImport(Sparkle)
import Sparkle
#endif

@main struct LegendApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        let controller = LegendController()
        app.delegate = controller
        app.run()
        withExtendedLifetime(controller) {}
    }
}

@MainActor final class LegendController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let settings = LegendSettings()
    private(set) lazy var overlay = OverlayController(settings: settings)
    private(set) lazy var hyper = HyperService(settings: settings, overlay: overlay)
    private var window: NSWindow?
    private var statusItem: NSStatusItem?
    private var statusMenu: NSMenu?
    private var launched = false
    private var menuBarObserver: NSObjectProtocol?
    #if canImport(Sparkle)
    private var updater: SPUStandardUpdaterController?
    #endif

    func applicationDidFinishLaunching(_ notification: Notification) {
        settings.onChange = { [weak self] old, new in
            guard let self else { return }
            if old.dock != new.dock || old.menuBar != new.menuBar { updateVisibility() }
            hyper.configurationChanged(old, new)
        }
        #if canImport(Sparkle)
        if Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") != nil {
            updater = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
        }
        #endif
        hyper.start()
        updateVisibility()
        refreshLogin()
        menuBarObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, NSApp.isActive else { return }
                self.hyper.refresh()
                self.refreshLogin()
            }
        }
        if settings.needsOnboarding { openSettings() }
        launched = true
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if launched { openSettings() }
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationWillTerminate(_ notification: Notification) {
        hyper.stop()
        settings.save()
        if let menuBarObserver { NSWorkspace.shared.notificationCenter.removeObserver(menuBarObserver) }
    }

    @objc func openSettings() {
        if window == nil {
            let view = SettingsView(controller: self, settings: settings)
            let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
            let available = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1360, height: 940)
            let size = NSSize(width: min(1320, available.width - 32), height: min(900, available.height - 40))
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                                  backing: .buffered, defer: false)
            window.title = LegendSettings.isTestingBuild ? "Legend Testing Settings" : "Legend Settings"
            window.titlebarAppearsTransparent = true
            window.isReleasedWhenClosed = false
            window.minSize = NSSize(width: 735, height: 520)
            window.contentViewController = NSHostingController(rootView: view)
            window.setFrameOrigin(NSPoint(x: available.midX - window.frame.width / 2,
                                          y: available.midY - window.frame.height / 2))
            window.setFrameAutosaveName("Legend Settings Keyboard Editor")
            self.window = window
        }
        if window?.isMiniaturized == true { window?.deminiaturize(nil) }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        hyper.refresh()
        refreshLogin()
    }

    private func updateVisibility() {
        let policy: NSApplication.ActivationPolicy = settings.config.dock ? .regular : .accessory
        if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
        if settings.config.menuBar && statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            let icon = Bundle.main.url(forResource: "LegendMenu", withExtension: "png").flatMap(NSImage.init(contentsOf:)) ?? NSImage(systemSymbolName: "command", accessibilityDescription: "Legend")
            icon?.size = NSSize(width: 19, height: 19)
            icon?.isTemplate = true
            item.button?.image = icon
            item.button?.toolTip = LegendSettings.isTestingBuild ? "Legend Testing" : "Legend"
            let menu = NSMenu()
            menu.delegate = self
            item.menu = menu
            statusMenu = menu
            statusItem = item
        } else if !settings.config.menuBar, let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
            self.statusItem = nil
            statusMenu = nil
        }
        let appMenu = NSMenu()
        appMenu.addItem(NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ","))
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: "Quit Legend", action: #selector(quit), keyEquivalent: "q"))
        appMenu.items.forEach { $0.target = self }
        let root = NSMenu()
        let title = NSMenuItem()
        title.submenu = appMenu
        root.addItem(title)
        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        root.addItem(editItem)
        NSApp.mainMenu = root
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        hyper.refresh()
        menu.removeAllItems()
        menu.addItem(NSMenuItem(title: settings.status, action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        add(settings.config.enabled ? "Disable Hyperkey" : "Enable Hyperkey", #selector(toggleEnabled), to: menu)
        add(settings.config.overlayEnabled ? "Disable visual overlay" : "Enable visual overlay", #selector(toggleOverlay), to: menu)
        add("Preview Keyboard", #selector(preview), to: menu)
        menu.addItem(.separator())
        add("Settings…", #selector(openSettings), to: menu, key: ",")
        add("Check for Updates…", #selector(checkForUpdates), to: menu)
        add("Quit Legend", #selector(quit), to: menu, key: "q")
    }

    private func add(_ title: String, _ action: Selector, to menu: NSMenu, key: String = "") {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
    }

    @objc private func toggleEnabled() { settings.config.enabled.toggle() }
    @objc private func toggleOverlay() { settings.config.overlayEnabled.toggle() }
    @objc func preview() { overlay.show(preview: true) }
    @objc func quit() { NSApp.terminate(nil) }

    var updatesAvailable: Bool {
        #if canImport(Sparkle)
        return updater != nil
        #else
        return false
        #endif
    }

    @objc func checkForUpdates() {
        #if canImport(Sparkle)
        if let updater { updater.checkForUpdates(nil); return }
        #endif
        openSettings()
        settings.issue = "Automatic updates are available in distribution builds with a configured signing key."
    }

    func refreshLogin() {
        guard !LegendSettings.isTestingBuild else { return }
        let status = SMAppService.mainApp.status
        settings.loginEnabled = status == .enabled
        settings.loginNeedsApproval = status == .requiresApproval
    }

    func setLogin(_ enabled: Bool) {
        guard !LegendSettings.isTestingBuild else { return }
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch { settings.issue = error.localizedDescription }
        refreshLogin()
    }

    var runningRemappers: [String] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard let id = app.bundleIdentifier?.lowercased() else { return nil }
            return id.contains("karabiner") || id.hasSuffix(".hyperkey") ? app.localizedName : nil
        }.reduce(into: Set<String>()) { $0.insert($1) }.sorted()
    }

    func importConfig() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try settings.replace(with: LegendSettings.read(url)) }
        catch { settings.issue = error.localizedDescription }
    }

    func exportConfig() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Legend Configuration.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try LegendSettings.write(settings.config, to: url) }
        catch { settings.issue = error.localizedDescription }
    }
}

#if canImport(Sparkle)
extension LegendController: SPUUpdaterDelegate {
    func allowedChannels(for updater: SPUUpdater) -> Set<String> {
        settings.config.prerelease ? ["prerelease"] : []
    }
}
#endif
