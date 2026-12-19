import Foundation

/// The trigger's remapping and tap behaviour; visual presentation is handled
/// independently by LayerHoldState.
struct HyperState {
    private(set) var held = false
    private(set) var used = false

    mutating func press() {
        guard !held else { return }
        held = true
    }

    mutating func shortcut() {
        if held { used = true }
    }

    mutating func release(_ behavior: TapBehavior) -> TapBehavior {
        guard held else { return .nothing }
        let result: TapBehavior = used ? .nothing : behavior
        self = Self()
        return result
    }

    mutating func reset() { self = Self() }
}

struct ModifierFlags {
    struct Side {
        let key: UInt16
        let low: UInt64
        let high: UInt64
    }
    // Device side masks are defined by IOKit/hidsystem/IOLLEvent.h.
    static let sides: [Side] = [
        Side(key: 59, low: 1, high: 1 << 18), Side(key: 62, low: 0x2000, high: 1 << 18),
        Side(key: 58, low: 0x20, high: 1 << 19), Side(key: 61, low: 0x40, high: 1 << 19),
        Side(key: 56, low: 2, high: 1 << 17), Side(key: 60, low: 4, high: 1 << 17),
        Side(key: 55, low: 8, high: 1 << 20), Side(key: 54, low: 0x10, high: 1 << 20)
    ]
    static let caps: UInt64 = 1 << 16

    static func stripping(_ key: UInt16, from flags: UInt64) -> UInt64 {
        guard let side = sides.first(where: { $0.key == key }),
              let other = sides.first(where: { $0.high == side.high && $0.key != key })
        else { return flags }
        var result = flags & ~side.low
        if result & other.low == 0 { result &= ~side.high }
        return result
    }

    static func hyperSides(trigger: UInt16, shift: Bool) -> [Side] {
        stride(from: 0, to: sides.count, by: 2).compactMap { index in
            let side = sides[index]
            if !shift && side.key == 56 { return nil }
            return side.key == trigger ? sides[index + 1] : side
        }
    }

    static func applying(_ modifiers: [Side], to flags: UInt64) -> UInt64 {
        modifiers.reduce(flags) { $0 | $1.high | $1.low }
    }
}

/// Tracks only the physical modifier whose flagsChanged event arrived. Never infer
/// a physical four-key chord from the synthetic flags emitted by Hyperkey.
struct PhysicalModifierState {
    private(set) var flags: UInt64 = 0

    mutating func reset(flags: UInt64 = 0) {
        self.flags = flags
    }

    mutating func changed(key: UInt16, flags eventFlags: UInt64) {
        guard let side = ModifierFlags.sides.first(where: { $0.key == key }),
              let other = ModifierFlags.sides.first(where: { $0.high == side.high && $0.key != key })
        else { return }
        let down: Bool
        if eventFlags & side.low != 0 { down = true }
        else if eventFlags & other.low != 0 { down = false }
        else { down = eventFlags & side.high != 0 && flags & side.low == 0 }
        if down { flags |= side.low | side.high }
        else { flags = ModifierFlags.stripping(key, from: flags) }
    }

    func layer(hyperHeld: Bool) -> ModifierLayer? {
        hyperHeld ? .hyperkey : ModifierLayer.physical(flags: flags)
    }
}

/// Recognizes a tap followed by a held press of the same layer.
struct LayerHoldState {
    enum Effect: Equatable {
        case none, hide, schedule(ModifierLayer), show(ModifierLayer)
    }

    private struct Press {
        let startedAt: TimeInterval
        var tapLayer: ModifierLayer?
    }

    private static let tapInterval: TimeInterval = 0.5
    private var heldLayer: ModifierLayer?
    private var press: Press?
    private var firstTap: (layer: ModifierLayer, releasedAt: TimeInterval)?
    private var candidate: ModifierLayer?
    private(set) var visible: ModifierLayer?
    private var presented = false

    mutating func transition(to layer: ModifierLayer?, enabled: Bool, at time: TimeInterval) -> Effect {
        let previous = heldLayer
        heldLayer = layer
        guard previous != layer else { return enabled ? .none : hide() }

        // Standard chords finish on full release. Hyperkey has its own trigger,
        // so, for example, Shift can stay down between two Hyperkey presses.
        guard let layer, previous != .hyperkey || presented else {
            if let press {
                if let tapLayer = press.tapLayer, time - press.startedAt <= Self.tapInterval {
                    firstTap = (tapLayer, time)
                } else {
                    firstTap = nil
                }
            }
            press = nil
            presented = false
            return hide()
        }

        if presented {
            guard enabled else { return hide() }
            if visible != nil {
                visible = layer
                return .show(layer)
            }
            candidate = layer
            return .schedule(layer)
        }

        if previous == nil || layer == .hyperkey { press = Press(startedAt: time) }
        // Releasing part of a chord never counts as pressing a different layer.
        if let previous, layer != .hyperkey, layer.rawValue & previous.rawValue == layer.rawValue {
            return hide()
        }
        guard press != nil else { return .none }
        press?.tapLayer = enabled ? layer : nil
        if enabled, let firstTap, firstTap.layer == layer,
           time - firstTap.releasedAt <= Self.tapInterval {
            self.firstTap = nil
            candidate = layer
            return .schedule(layer)
        }
        return hide()
    }

    mutating func interrupt() -> Effect {
        press = nil
        firstTap = nil
        presented = false
        return hide()
    }

    mutating func delayElapsed(for layer: ModifierLayer) -> Effect {
        guard candidate == layer else { return .none }
        candidate = nil
        presented = true
        visible = layer
        return .show(layer)
    }

    mutating func reset(heldLayer: ModifierLayer? = nil) {
        self = Self()
        self.heldLayer = heldLayer
    }

    private mutating func hide() -> Effect {
        guard candidate != nil || visible != nil else { return .none }
        candidate = nil
        visible = nil
        return .hide
    }
}
