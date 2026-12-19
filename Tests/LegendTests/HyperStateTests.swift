import Testing
@testable import Legend

@Test func remappingTapAndShortcutBehaviour() {
    var state = HyperState()
    for behavior in TapBehavior.allCases {
        state.press()
        state.press()
        #expect(state.held)
        #expect(state.release(behavior) == behavior)
    }
    state.press()
    state.shortcut()
    state.shortcut()
    #expect(state.used)
    #expect(state.release(.escape) == .nothing)
    #expect(!state.held)
    state.press()
    state.reset()
    #expect(state.release(.escape) == .nothing)
}

@Test func layerTransitionsReuseVisiblePresentation() {
    var state = LayerHoldState()
    #expect(state.transition(to: .command, eligible: true) == .schedule(.command))
    #expect(state.transition(to: .shiftCommand, eligible: true) == .schedule(.shiftCommand))
    #expect(state.delayElapsed(for: .command) == .none)
    #expect(state.delayElapsed(for: .shiftCommand) == .show(.shiftCommand))
    #expect(state.transition(to: .command, eligible: true) == .show(.command))
    #expect(state.transition(to: .command, eligible: true) == .none)
    #expect(state.transition(to: .hyperkey, eligible: true) == .show(.hyperkey))
    #expect(state.transition(to: nil, eligible: false) == .hide)
    #expect(state.visible == nil)
}

@Test func shortcutDismissesAndBlocksUntilRelease() {
    var state = LayerHoldState()
    for layer in [ModifierLayer.command, .hyperkey] {
        #expect(state.transition(to: layer, eligible: true) == .schedule(layer))
        #expect(state.shortcut() == .hide)
        #expect(state.delayElapsed(for: layer) == .none)
        #expect(state.transition(to: .shiftCommand, eligible: true) == .hide)
        #expect(state.transition(to: nil, eligible: false) == .hide)
        #expect(state.transition(to: layer, eligible: true) == .schedule(layer))
        #expect(state.delayElapsed(for: layer) == .show(layer))
        #expect(state.shortcut() == .hide)
        #expect(state.visible == nil)
        #expect(state.transition(to: nil, eligible: false) == .hide)
    }
}

@Test func disabledAndExcludedLayersDoNotPresent() {
    var state = LayerHoldState()
    #expect(state.transition(to: .option, eligible: false) == .hide)
    #expect(state.delayElapsed(for: .option) == .none)
    #expect(state.transition(to: .optionShift, eligible: true) == .schedule(.optionShift))
    #expect(state.delayElapsed(for: .optionShift) == .show(.optionShift))
    #expect(state.transition(to: .option, eligible: false) == .hide)
    #expect(state.transition(to: .optionShift, eligible: true) == .schedule(.optionShift))
    #expect(state.delayElapsed(for: .optionShift) == .show(.optionShift))
    #expect(state.transition(to: .optionShift, eligible: false) == .hide)
    #expect(state.visible == nil)
}

@Test func physicalCombinationsAreDistinctFromHyperkey() {
    for bits in 1...15 {
        let flags: UInt64 = [(1, 20), (2, 19), (4, 18), (8, 17)].reduce(0) {
            $0 | (bits & $1.0 != 0 ? UInt64(1) << $1.1 : 0)
        }
        #expect(ModifierLayer.physical(flags: flags)?.rawValue == bits)
        var physical = PhysicalModifierState()
        physical.reset(flags: flags)
        #expect(physical.layer(hyperHeld: true) == .hyperkey)
        #expect(physical.layer(hyperHeld: false)?.rawValue == bits)
    }
    #expect(ModifierLayer.physical(flags: ModifierFlags.caps) == nil)
    #expect(ModifierLayer.allCases.count == 16)
}

@Test func physicalModifierTrackingIgnoresUnrelatedSyntheticFlags() {
    var physical = PhysicalModifierState()
    // Left Command, Right Option (remapping trigger), then physical Shift.
    physical.changed(key: 55, flags: (1 << 20) | 8)
    physical.changed(key: 61, flags: (1 << 20) | (1 << 19) | 8 | 0x40)
    #expect(physical.layer(hyperHeld: true) == .hyperkey)
    let fakeFlags = ModifierFlags.applying(ModifierFlags.hyperSides(trigger: 61, shift: true), to: 0)
    physical.changed(key: 60, flags: fakeFlags | 4 | 0x40)
    #expect(physical.layer(hyperHeld: true) == .hyperkey)
    physical.changed(key: 61, flags: fakeFlags)
    #expect(physical.layer(hyperHeld: false) == .shiftCommand)
    physical.changed(key: 60, flags: (1 << 20) | 8)
    #expect(physical.layer(hyperHeld: false) == .command)
    physical.changed(key: 55, flags: 0)
    #expect(physical.layer(hyperHeld: false) == nil)
}

@Test func bothPhysicalSidesRemainHeldUntilLastRelease() {
    var physical = PhysicalModifierState()
    physical.changed(key: 55, flags: (1 << 20) | 8)
    physical.changed(key: 54, flags: (1 << 20) | 8 | 0x10)
    physical.changed(key: 55, flags: (1 << 20) | 0x10)
    #expect(physical.layer(hyperHeld: false) == .command)
    physical.changed(key: 54, flags: 0)
    #expect(physical.layer(hyperHeld: false) == nil)
}

@Test func rightOptionDoesNotClearLeftOption() {
    let left = ModifierFlags.sides.first { $0.key == 58 }!
    let right = ModifierFlags.sides.first { $0.key == 61 }!
    #expect(ModifierFlags.stripping(61, from: left.low | right.low | right.high) == left.low | left.high)
    #expect(ModifierFlags.stripping(61, from: right.low | right.high) == 0)
}

@Test func shiftPreferencePreservesPhysicalShift() {
    let physicalRightShift: UInt64 = (1 << 17) | 4
    let noShift = ModifierFlags.hyperSides(trigger: 61, shift: false)
    let shifted = ModifierFlags.hyperSides(trigger: 61, shift: true)
    #expect(noShift.count == 3)
    #expect(shifted.count == 4)
    #expect(ModifierFlags.applying(noShift, to: 0) & physicalRightShift == 0)
    #expect(ModifierFlags.applying(noShift, to: physicalRightShift) & physicalRightShift == physicalRightShift)
}

@Test func leftSideTriggersSynthesizeTheOppositeSide() {
    for key: UInt16 in [55, 58, 59] {
        let modifiers = ModifierFlags.hyperSides(trigger: key, shift: true)
        #expect(!modifiers.contains { $0.key == key })
        #expect(modifiers.count == 4)
    }
}
