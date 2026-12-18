import Foundation

struct HyperState {
    enum Overlay { case none, schedule, cancel }
    struct Effect {
        var overlay: Overlay = .none
        var tap: TapBehavior = .nothing
    }

    private(set) var held = false
    private(set) var used = false
    private(set) var shown = false

    mutating func press() -> Effect {
        guard !held else { return Effect() }
        held = true
        return Effect(overlay: .schedule)
    }

    mutating func shortcut() -> Effect {
        guard held, !used else { return Effect() }
        used = true
        return Effect(overlay: shown ? .none : .cancel)
    }

    mutating func delayElapsed() -> Bool {
        guard held, !used, !shown else { return false }
        shown = true
        return true
    }

    mutating func release(_ behavior: TapBehavior) -> Effect {
        guard held else { return Effect() }
        let result = Effect(overlay: .cancel, tap: used ? .nothing : behavior)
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
