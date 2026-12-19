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

/// A single overlay session, independent of modifier remapping.
struct LayerHoldState {
    enum Effect: Equatable {
        case none, hide, schedule(ModifierLayer), show(ModifierLayer)
    }

    private(set) var candidate: ModifierLayer?
    private(set) var visible: ModifierLayer?
    private(set) var blocked = false

    mutating func transition(to layer: ModifierLayer?, eligible: Bool) -> Effect {
        if layer == nil {
            self = Self()
            return .hide
        }
        guard !blocked, eligible else {
            candidate = nil
            visible = nil
            return .hide
        }
        guard candidate != layer, let layer else { return .none }
        candidate = layer
        if visible != nil {
            visible = layer
            return .show(layer)
        }
        return .schedule(layer)
    }

    mutating func shortcut() -> Effect {
        guard candidate != nil || visible != nil else {
            // A shortcut may have been used in a disabled intermediate layer.
            blocked = true
            return .hide
        }
        blocked = true
        candidate = nil
        visible = nil
        return .hide
    }

    mutating func delayElapsed(for layer: ModifierLayer) -> Effect {
        guard !blocked, candidate == layer, visible == nil else { return .none }
        visible = layer
        return .show(layer)
    }

    mutating func reset() { self = Self() }
}
