import AppKit
import SwiftUI

@MainActor final class OverlayLabelState: ObservableObject {
    @Published private(set) var shiftHeld = false

    func setShiftHeld(_ held: Bool) {
        if shiftHeld != held { shiftHeld = held }
    }
}

@MainActor final class OverlayController {
    private let settings: LegendSettings
    let labels = OverlayLabelState()
    private var panel: NSPanel?
    private var previewTimer: DispatchWorkItem?
    private var presentations = 0
    private var heldPresentation = false

    init(settings: LegendSettings) { self.settings = settings }

    func show(layer: ModifierLayer = .hyperkey, preview: Bool = false) {
        let config = settings.config
        guard !preview || !heldPresentation else { return }
        // Keep the existing screen, window and hosting view for a live layer change.
        let switching = heldPresentation && !preview && panel?.isVisible == true
        guard let screen = (switching ? panel?.screen : nil) ?? targetScreen(config.display) else { return }
        let panel = panel ?? makePanel()
        self.panel = panel
        let frame = screen.visibleFrame
        let width = frame.width - 24
        let unit = KeyboardView.unit(fitting: width - 2 * OverlaySurface.horizontalInset,
                                     config: config, showsNavigation: config.showNavigation)
        let rows = CGFloat(6 + KeyboardGeometry.overlayExtras(config, layer: layer).count)
        let maxKeyHeight = (frame.height * 0.78 - 72) / (rows * 1.12)
        let keyHeight = min(maxKeyHeight, min(82, max(36, unit * 0.91)) * config.overlayScale)
        let surface = OverlaySurface(config: config, width: width, unit: unit,
                                     keyHeight: keyHeight, layer: layer, labels: labels)
        let host: NSHostingView<OverlaySurface>
        if switching, let existing = panel.contentView as? NSHostingView<OverlaySurface> {
            host = existing
            host.rootView = surface
        } else {
            host = NSHostingView(rootView: surface)
            panel.contentView = host
        }
        let size = host.fittingSize
        panel.setFrame(NSRect(x: frame.minX + 12, y: frame.midY - size.height / 2,
                              width: width, height: size.height), display: true)
        heldPresentation = !preview
        if switching { return }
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

    func hideHeldPresentation() {
        if heldPresentation { hide() }
    }

    func hide(immediate: Bool = false) {
        previewTimer?.cancel()
        heldPresentation = false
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
