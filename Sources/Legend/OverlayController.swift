import AppKit
import SwiftUI

@MainActor final class OverlayController {
    private let settings: LegendSettings
    private var panel: NSPanel?
    private var previewTimer: DispatchWorkItem?
    private var presentations = 0

    init(settings: LegendSettings) { self.settings = settings }

    func show(preview: Bool = false) {
        let config = settings.config
        guard let screen = targetScreen(config.display) else { return }
        let panel = panel ?? makePanel()
        self.panel = panel
        let width = screen.visibleFrame.width
        let height = screen.visibleFrame.height
        let units: CGFloat = config.showNavigation ? 20.4 : 16.4
        let hasExtended = config.showNavigation && (
            KeyboardGeometry.keypad.flatMap { $0 }.contains { config.decorations[$0.id]?.isEmpty == false } ||
            KeyboardGeometry.extendedFunctions.contains { config.decorations[$0.id]?.isEmpty == false }
        )
        let verticalUnits: CGFloat = hasExtended ? 15.3 : 8.4
        let unit = min(46 * config.overlayScale, (width - 24) / units, (height - 64) / verticalUnits)
        let host = NSHostingView(rootView: OverlaySurface(config: config, unit: unit))
        panel.contentView = host
        let size = host.fittingSize
        let frame = screen.visibleFrame
        panel.setFrame(NSRect(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2,
                              width: size.width, height: size.height), display: true)
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let opacity = config.overlayOpacity
        presentations += 1
        panel.alphaValue = panel.isVisible || reduceMotion ? opacity : 0
        panel.orderFrontRegardless()
        if !reduceMotion {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.13
                panel.animator().alphaValue = opacity
            }
        }
        previewTimer?.cancel()
        if preview {
            let work = DispatchWorkItem { [weak self] in self?.hide() }
            previewTimer = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: work)
        }
    }

    func hide(immediate: Bool = false) {
        previewTimer?.cancel()
        guard let panel, panel.isVisible else { return }
        presentations += 1
        let generation = presentations
        if immediate || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.orderOut(nil)
            panel.contentView = nil
        } else {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.09
                panel.animator().alphaValue = 0
            } completionHandler: { [weak self, weak panel] in
                Task { @MainActor in
                    guard self?.presentations == generation else { return }
                    panel?.orderOut(nil)
                    panel?.contentView = nil
                }
            }
        }
    }

    private func makePanel() -> NSPanel {
        let panel = KeyboardPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                  backing: .buffered, defer: false)
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.isMovable = false
        panel.isReleasedWhenClosed = false
        return panel
    }

    private func targetScreen(_ selection: OverlayDisplay) -> NSScreen? {
        let screens = NSScreen.screens
        let pointer = screens.first { $0.frame.contains(NSEvent.mouseLocation) }
        if selection == .main { return screens.first ?? pointer }
        if selection == .active {
            if let window = NSApp.keyWindow, let screen = window.screen { return screen }
            let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier
            let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] ?? []
            let window = windows.first {
                $0[kCGWindowOwnerPID as String] as? pid_t == pid && $0[kCGWindowLayer as String] as? Int == 0
            }
            if let main = screens.first, let bounds = window?[kCGWindowBounds as String] as? [String: Any],
               let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary) {
                let center = CGPoint(x: rect.midX, y: main.frame.maxY - rect.midY)
                if let screen = screens.first(where: { $0.frame.contains(center) }) { return screen }
            }
        }
        return pointer ?? screens.first
    }
}

private final class KeyboardPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
