import Testing
@testable import Legend

@Test func fastShortcutsCancelPresentation() {
    var state = HyperState()
    #expect(state.press().overlay == .schedule)
    #expect(state.shortcut().overlay == .cancel)
    let ignoredDelay = state.delayElapsed()
    #expect(!ignoredDelay)
    #expect(state.shortcut().overlay == .none)
    #expect(state.release(.escape).tap == .nothing)
    #expect(!state.held)
}

@Test func visibleOverlaySurvivesRepeatedShortcutsUntilRelease() {
    var state = HyperState()
    _ = state.press()
    let presented = state.delayElapsed()
    #expect(presented)
    let ignoredDelay = state.delayElapsed()
    #expect(!ignoredDelay)
    #expect(state.shortcut().overlay == .none)
    #expect(state.shortcut().overlay == .none)
    #expect(state.release(.nothing).overlay == .cancel)
    #expect(!state.shown)
}

@Test func tapBehaviorsAndInterruptedHolds() {
    var state = HyperState()
    for behavior in TapBehavior.allCases {
        _ = state.press()
        #expect(state.press().overlay == .none)
        #expect(state.release(behavior).tap == behavior)
    }
    _ = state.press()
    state.reset()
    let ignoredDelay = state.delayElapsed()
    #expect(!ignoredDelay)
    #expect(state.release(.escape).tap == .nothing)
    _ = state.press()
    let presented = state.delayElapsed()
    #expect(presented)
    #expect(state.release(.escape).tap == .escape)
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
