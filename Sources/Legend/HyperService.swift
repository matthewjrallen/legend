import AppKit
import ApplicationServices
import Carbon
import IOKit.hid

@MainActor final class HyperService {
    private let settings: LegendSettings
    private let overlay: OverlayController
    private var state = HyperState()
    private var physicalModifiers = PhysicalModifierState()
    private var layerHold = LayerHoldState()
    private var holdGeneration = 0
    private var frontmostBundleID: String?
    private var frontmostPath: String?
    private var tap: CFMachPort?
    private var tapLocation: CGEventTapLocation = .cgSessionEventTap
    private var pressTime: TimeInterval = 0
    private var otherModifierUsed = false
    private var displayAsleep = false
    private var source: CFRunLoopSource?
    private var healthTimer: Timer?
    private var holdTask: DispatchWorkItem?
    private var keyboardDevices: IOHIDManager?
    private var readsCapsInput = false
    private var capsDevices: Set<ObjectIdentifier> = []
    private var capsBaseline: UInt64 = 0
    private var physical: UInt64 = 0
    private var triggerIsDown = false
    private var suppressUntilRelease = false
    private var asleep = false
    private var locked = false
    private var paused = false
    private let tag: Int64 = 0x4C4547454E44
    private let eventSource = CGEventSource(stateID: .privateState)
    private var notifications: [(NotificationCenter, NSObjectProtocol)] = []
    private var displayModifiers: [ModifierFlags.Side] = []

    init(settings: LegendSettings, overlay: OverlayController) {
        self.settings = settings
        self.overlay = overlay
    }

    func start() {
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.willSleepNotification) { $0.asleep = true; $0.refresh() }
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.didWakeNotification) { $0.asleep = false; $0.refresh() }
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.sessionDidResignActiveNotification) { $0.locked = true; $0.refresh() }
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.sessionDidBecomeActiveNotification) { $0.locked = false; $0.refresh() }
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.screensDidSleepNotification) { $0.displayAsleep = true; $0.refresh() }
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.screensDidWakeNotification) { $0.displayAsleep = false; $0.refresh() }
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.didActivateApplicationNotification) {
            $0.updateFrontmostApplication()
            if $0.layerHold.visible == nil { $0.applyLayer($0.layerHold.interrupt()) }
            $0.updateLayer()
        }
        updateFrontmostApplication()
        healthTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        healthTimer?.tolerance = 0.6
        refresh()
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name, action: @escaping (HyperService) -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if let self { action(self) } }
        }
        notifications.append((center, token))
    }

    func stop() {
        healthTimer?.invalidate()
        notifications.forEach { $0.0.removeObserver($0.1) }
        notifications.removeAll()
        detach()
    }

    func configurationChanged(_ old: LegendConfiguration, _ new: LegendConfiguration) {
        if old.enabled != new.enabled || old.trigger != new.trigger ||
            old.includeShift != new.includeShift || old.tapBehavior != new.tapBehavior {
            detach()
            refresh()
        }
        if old.overlayEnabled != new.overlayEnabled ||
            old.excludedApplications != new.excludedApplications ||
            ModifierLayer.allCases.contains(where: {
                old[$0].enabled != new[$0].enabled || old[$0].holdDelay != new[$0].holdDelay
            }) {
            if layerHold.visible == nil { applyLayer(layerHold.interrupt()) }
            updateLayer()
        }
    }

    var isPaused: Bool { paused }
    func togglePause() { paused.toggle(); refresh() }

    func requestAccessibility() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        openPrivacy("Privacy_Accessibility")
    }

    func requestInputMonitoring() {
        _ = CGRequestListenEventAccess()
        openPrivacy("Privacy_ListenEvent")
    }

    func requestPosting() {
        _ = CGRequestPostEventAccess()
        openPrivacy("Privacy_Accessibility")
    }

    private func openPrivacy(_ anchor: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") {
            NSWorkspace.shared.open(url)
        }
    }

    func refresh() {
        let accessibility = AXIsProcessTrusted()
        if settings.accessibility != accessibility { settings.accessibility = accessibility }
        if settings.config.trigger == .capsLock {
            let listen = CGPreflightListenEventAccess()
            if settings.inputMonitoring != listen { settings.inputMonitoring = listen }
        }
        let post = CGPreflightPostEventAccess()
        if settings.postEvents != post { settings.postEvents = post }
        let status: String
        if !settings.config.enabled { status = "Hyperkey is off" }
        else if paused { status = "Temporarily paused" }
        else if LegendSettings.isTestingBuild &&
            !NSRunningApplication.runningApplications(withBundleIdentifier: "com.matthewjrallen.legend").isEmpty {
            status = "Quit installed Legend before testing"
        }
        else if asleep || locked || displayAsleep { status = "Session inactive" }
        else if !settings.accessibility || !settings.postEvents { status = "Accessibility permission required" }
        else if settings.config.trigger == .capsLock && !settings.inputMonitoring { status = "Input Monitoring required for Caps Lock" }
        else if IsSecureEventInputEnabled() { status = "Paused by Secure Input" }
        else {
            if let tap, !CGEvent.tapIsEnabled(tap: tap) { recoverTap() }
            if tap == nil { attach() }
            // A suppressed modifier is not reliably represented by Quartz key-state polling.
            // Leave active holds to their release event or a tap/session reset.
            let ready = tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false
            setStatus(ready ? "Hyperkey is active" : "Waiting for keyboard access")
            return
        }
        detach()
        setStatus(status)
    }

    private func setStatus(_ status: String) {
        if settings.status != status { settings.status = status }
    }

    private func attach() {
        let types: [CGEventType] = [.flagsChanged, .keyDown, .keyUp, .leftMouseDown, .rightMouseDown, .otherMouseDown,
                                     .leftMouseUp, .rightMouseUp, .otherMouseUp, .scrollWheel,
                                     .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: CGEventTapCallBack = { proxy, type, event, info in
            guard let info else { return Unmanaged.passUnretained(event) }
            return MainActor.assumeIsolated {
                Unmanaged<HyperService>.fromOpaque(info).takeUnretainedValue().receive(proxy, type, event)
            }
        }
        let locations: [CGEventTapLocation] = [.cghidEventTap, .cgSessionEventTap]
        var candidate: CFMachPort?
        for location in locations {
            if let created = CGEvent.tapCreate(tap: location, place: .headInsertEventTap,
                                               options: .defaultTap, eventsOfInterest: mask,
                                               callback: callback, userInfo: context) {
                tapLocation = location
                candidate = created
                break
            }
        }
        guard let newTap = candidate, let runLoopSource = CFMachPortCreateRunLoopSource(nil, newTap, 0) else { return }
        if !watchKeyboardDevices(context, readCapsInput: settings.config.trigger == .capsLock) {
            CFMachPortInvalidate(newTap)
            return
        }
        tap = newTap
        source = runLoopSource
        let flags = CGEventSource.flagsState(.hidSystemState)
        physical = flags.rawValue
        physicalModifiers.reset(flags: flags.rawValue)
        layerHold.reset(heldLayer: physicalModifiers.layer(hyperHeld: false))
        overlay.labels.setShiftHeld(flags.contains(.maskShift))
        capsBaseline = physical & ModifierFlags.caps
        suppressUntilRelease = settings.config.trigger != .capsLock &&
            CGEventSource.keyState(.hidSystemState, key: settings.config.trigger.code)
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: newTap, enable: true)
    }

    private func detach() {
        resetHold()
        overlay.labels.setShiftHeld(false)
        triggerIsDown = false
        suppressUntilRelease = false
        if let keyboardDevices {
            IOHIDManagerUnscheduleFromRunLoop(keyboardDevices, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            if readsCapsInput { IOHIDManagerClose(keyboardDevices, IOOptionBits(0)) }
        }
        keyboardDevices = nil
        readsCapsInput = false
        capsDevices.removeAll()
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
    }

    private func recoverTap() {
        resetHold()
        triggerIsDown = false
        capsDevices.removeAll()
        suppressUntilRelease = settings.config.trigger != .capsLock &&
            CGEventSource.keyState(.hidSystemState, key: settings.config.trigger.code)
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        physicalModifiers.reset(flags: CGEventSource.flagsState(.hidSystemState).rawValue)
        layerHold.reset(heldLayer: physicalModifiers.layer(hyperHeld: false))
        overlay.labels.setShiftHeld(CGEventSource.flagsState(.hidSystemState).contains(.maskShift))
    }

    private func watchKeyboardDevices(_ context: UnsafeMutableRawPointer, readCapsInput: Bool) -> Bool {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(0))
        IOHIDManagerSetDeviceMatching(manager, [kIOHIDDeviceUsagePageKey: 1, kIOHIDDeviceUsageKey: 6] as CFDictionary)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { info, _, _, _ in
            guard let info else { return }
            MainActor.assumeIsolated {
                let service = Unmanaged<HyperService>.fromOpaque(info).takeUnretainedValue()
                service.recoverTap()
            }
        }, context)

        // Ordinary triggers only observe keyboard connection changes.
        if readCapsInput {
            IOHIDManagerSetInputValueMatching(manager, [
                kIOHIDElementUsagePageKey: 7, kIOHIDElementUsageKey: 0x39
            ] as CFDictionary)
            IOHIDManagerRegisterInputValueCallback(manager, { info, result, _, value in
                guard result == kIOReturnSuccess, let info else { return }
                let element = IOHIDValueGetElement(value)
                guard IOHIDElementGetUsagePage(element) == 7, IOHIDElementGetUsage(element) == 0x39 else { return }
                let device = IOHIDElementGetDevice(element)
                let down = IOHIDValueGetIntegerValue(value) != 0
                MainActor.assumeIsolated {
                    let service = Unmanaged<HyperService>.fromOpaque(info).takeUnretainedValue()
                    service.handleCaps(device: ObjectIdentifier(device), down: down)
                }
            }, context)
            guard IOHIDManagerOpen(manager, IOOptionBits(0)) == kIOReturnSuccess else { return false }
        }

        readsCapsInput = readCapsInput
        keyboardDevices = manager
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        return true
    }

    private func handleCaps(device: ObjectIdentifier, down: Bool) {
        guard tap != nil, !IsSecureEventInputEnabled() else { return }
        let wasHeld = !capsDevices.isEmpty
        if down { capsDevices.insert(device) } else { capsDevices.remove(device) }
        if !wasHeld && !capsDevices.isEmpty { begin(proxy: nil) }
        else if wasHeld && capsDevices.isEmpty { end(proxy: nil) }
    }

    private func receive(_ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let passed = Unmanaged.passUnretained(event)
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            recoverTap()
            return passed
        }
        if event.getIntegerValueField(.eventSourceUserData) == tag { return passed }
        let trigger = settings.config.trigger
        let keyboard = type == .flagsChanged || type == .keyDown || type == .keyUp
        // Standard reference layers need only modifier transitions and the fact of a key-down.
        // The existing Caps Lock remapper also needs to identify its own trigger events.
        let key = (type == .flagsChanged || (keyboard && trigger == .capsLock))
            ? UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode)) : 0
        let flags = event.flags.rawValue
        physical = flags
        if type == .flagsChanged { physicalModifiers.changed(key: key, flags: flags) }

        // Only real Shift transitions reach this point. Our Hyperkey modifiers are tagged.
        if type == .flagsChanged && (key == 56 || key == 60) {
            overlay.labels.setShiftHeld(physicalModifiers.flags & (1 << 17) != 0)
        }

        if trigger == .capsLock && keyboard && key == trigger.code { return nil }
        if trigger != .capsLock && type == .flagsChanged && key == trigger.code,
           let side = ModifierFlags.sides.first(where: { $0.key == key }) {
            let other = ModifierFlags.sides.first { $0.high == side.high && $0.key != key }
            let down: Bool
            if flags & side.low != 0 { down = true }
            else if let other, flags & other.low != 0 { down = false }
            else { down = flags & side.high != 0 && !triggerIsDown }
            triggerIsDown = down
            if suppressUntilRelease {
                if !down { suppressUntilRelease = false; updateLayer() }
                return passed
            }
            if down { begin(proxy: proxy) } else { end(proxy: proxy) }
            return nil
        }

        if type == .flagsChanged { updateLayer() }
        let mouseDown = type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown
        switch type {
        case .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown,
             .leftMouseUp, .rightMouseUp, .otherMouseUp, .scrollWheel,
             .leftMouseDragged, .rightMouseDragged, .otherMouseDragged:
            applyLayer(layerHold.interrupt())
        default: break
        }
        if state.held && (type == .keyDown || mouseDown) {
            let first = !state.used
            state.shortcut()
            if first && type == .keyDown {
                DispatchQueue.main.async { [weak self] in
                    guard let self, !self.settings.tested else { return }
                    self.settings.tested = true
                }
            }
        }
        if state.held || trigger == .capsLock {
            event.flags = CGEventFlags(rawValue: ModifierFlags.applying(displayModifiers, to: base(flags)))
        }
        return passed
    }

    private func base(_ flags: UInt64) -> UInt64 {
        let trigger = settings.config.trigger
        if trigger == .capsLock { return (flags & ~ModifierFlags.caps) | capsBaseline }
        return ModifierFlags.stripping(trigger.code, from: flags)
    }

    private func begin(proxy: CGEventTapProxy?) {
        guard !state.held else { return }
        pressTime = ProcessInfo.processInfo.systemUptime
        otherModifierUsed = false
        displayModifiers = ModifierFlags.hyperSides(trigger: settings.config.trigger.code, shift: settings.config.includeShift)
        let baseFlags = base(physical)
        var effective = baseFlags
        for side in displayModifiers where (baseFlags & side.low) == 0 {
            effective |= side.low | side.high
            post(side.key, down: true, modifier: true, flags: effective, proxy: proxy)
        }
        state.press()
        updateLayer()
    }

    private func end(proxy: CGEventTapProxy?) {
        guard state.held else { return }
        releaseModifiers(base(physical), proxy: proxy)
        let elapsed = ProcessInfo.processInfo.systemUptime - pressTime
        let originalCaps = settings.config.trigger == .capsLock && settings.config.tapBehavior == .original
        let behavior = elapsed > 0.35 || otherModifierUsed || originalCaps ? .nothing : settings.config.tapBehavior
        let tapBehavior = state.release(behavior)
        updateLayer()
        let flags = base(physical)
        if tapBehavior == .escape {
            post(53, down: true, modifier: false, flags: flags, proxy: proxy)
            post(53, down: false, modifier: false, flags: flags, proxy: proxy)
        } else if tapBehavior == .original,
                  let side = ModifierFlags.sides.first(where: { $0.key == settings.config.trigger.code }) {
            post(side.key, down: true, modifier: true, flags: flags | side.low | side.high, proxy: proxy)
            post(side.key, down: false, modifier: true, flags: flags, proxy: proxy)
        }
    }

    private func releaseModifiers(_ flags: UInt64, proxy: CGEventTapProxy?) {
        var remaining = displayModifiers
        for side in displayModifiers.reversed() {
            remaining.removeLast()
            if flags & side.low == 0 {
                post(side.key, down: false, modifier: true, flags: ModifierFlags.applying(remaining, to: flags), proxy: proxy)
            }
        }
        displayModifiers.removeAll(keepingCapacity: true)
    }

    private func resetHold() {
        if state.held {
            let flags = CGEventSource.flagsState(.hidSystemState).rawValue
            // Preserve actual physical keys when relinquishing the trigger.
            releaseModifiers(flags, proxy: nil)
        }
        state.reset()
        physicalModifiers.reset()
        layerHold.reset()
        cancelOverlayDelay()
        overlay.hide(immediate: true)
    }

    private func post(_ key: UInt16, down: Bool, modifier: Bool, flags: UInt64, proxy: CGEventTapProxy?) {
        guard let event = CGEvent(keyboardEventSource: eventSource, virtualKey: key, keyDown: down) else { return }
        if modifier { event.type = .flagsChanged }
        event.flags = CGEventFlags(rawValue: flags)
        event.setIntegerValueField(.eventSourceUserData, value: tag)
        if let proxy { event.tapPostEvent(proxy) } else { event.post(tap: tapLocation) }
    }

    private func updateFrontmostApplication() {
        let app = NSWorkspace.shared.frontmostApplication
        frontmostBundleID = app?.bundleIdentifier
        frontmostPath = app?.bundleURL?.path
    }

    private func updateLayer() {
        guard tap != nil else { return }
        let layer = physicalModifiers.layer(hyperHeld: state.held)
        let config = settings.config
        guard config.overlayEnabled, !config.excludes(bundleID: frontmostBundleID, path: frontmostPath),
              !IsSecureEventInputEnabled(), !suppressUntilRelease else {
            applyLayer(layerHold.interrupt())
            layerHold.reset(heldLayer: layer)
            return
        }
        let enabled = layer.map { config[$0].enabled } == true
        applyLayer(layerHold.transition(to: layer, enabled: enabled, at: ProcessInfo.processInfo.systemUptime))
    }

    private func cancelOverlayDelay() {
        holdGeneration += 1
        holdTask?.cancel()
        holdTask = nil
    }

    private func applyLayer(_ effect: LayerHoldState.Effect) {
        switch effect {
        case .none: break
        case .hide:
            cancelOverlayDelay()
            overlay.hideHeldPresentation()
        case .show(let layer):
            cancelOverlayDelay()
            overlay.show(layer: layer)
        case .schedule(let layer):
            cancelOverlayDelay()
            let generation = holdGeneration
            let task = DispatchWorkItem { [weak self] in
                guard let self, self.holdGeneration == generation else { return }
                self.updateFrontmostApplication()
                self.updateLayer()
                self.applyLayer(self.layerHold.delayElapsed(for: layer))
            }
            holdTask = task
            DispatchQueue.main.asyncAfter(deadline: .now() + settings.config[layer].holdDelay, execute: task)
        }
    }
}
