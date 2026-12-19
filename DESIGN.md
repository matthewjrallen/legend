# Legend design

Legend is a remapper and a keyboard reference. The editor stores only labels and icon metadata. Nothing in the editor registers an action or changes another app's shortcuts.

## Keyboard input

`HyperService` owns one active Core Graphics tap. It tries the HID entry point and falls back to the login session when macOS will not grant the earlier tap. SwiftUI receives only state and status changes. The callback reads event type, flags and a virtual key code when needed. It modifies flags on the original events and emits tagged modifier transitions, preserving independent physical modifier sides. It never calls the Unicode extraction API.

Swift code interprets device side bits from `IOKit/hidsystem/IOLLEvent.h`. Aggregate flags alone would lose the difference between holding both Options and releasing just one. The synthetic sides avoid the trigger's own side where possible. Generated events carry a private process marker so the tap can identify its own transitions. An ordinary, synchronous callback posts via the tap proxy before subsequent events.

Caps Lock needs more than Core Graphics flags, which report the logical toggle. When selected, a nonseizing IOHIDManager filters keyboard input values to the Caps Lock usage and tracks physical presses by device. The tap removes Caps Lock toggle events and normalizes the flag to its initial state. IOKit service property remapping was considered, but it would write shared per-device mapping state and could compete with the user's settings or remappers. Caps Lock's raw callback and Quartz delivery are separate streams, so fast chords and LED state need physical checks. See [Apple’s Caps Lock note](https://developer.apple.com/library/archive/qa/qa1519/_index.html) and [Apple’s key remapping note](https://developer.apple.com/library/archive/technotes/tn2450/).

`HyperState` owns remapping and single-tap behaviour, which uses a 350 ms duration threshold. `LayerHoldState` recognizes a tap of up to half a second followed within half a second by a second press of the same layer. A cancellable main queue deadline applies that layer’s hold delay to the second press. A key press, click, drag or scroll cancels the gesture and dismisses a visible overlay.

State is cleared on disable, trigger changes, tap timeout, sleep, session inactivity, and quit. A low-frequency health timer checks permission state, Secure Input, and tap health. Ordinary modifiers end a hold on their release event. Polling their virtual key state can falsely report a release while the event tap suppresses the trigger. The HID manager watches for removed keyboards. It opens the devices for raw input only when Caps Lock is the trigger. Tap and IOKit callbacks run on the main common run loop and do only input bookkeeping. The overlay is constructed after the hold delay and its contents are released when it closes.

## Windows and lifecycle

The Settings window is a SwiftUI navigation split view hosted by an AppKit window. AppKit owns the menu bar, Dock activation policy and reopening. The overlay is a separate nonactivating panel that cannot become key or main and ignores mouse events. It uses a shared keyboard view with read-only keycaps. The panel joins Spaces when macOS permits it and respects Reduce Motion.

## Future keyboard themes

The keyboard editor and overlay share the keycap and deck drawing in `KeyboardView.swift`. A future theme selector can vary that drawing while keeping the physical layout and per-key decorations independent.

## Data

The configuration is versioned JSON with atomic writes and a short save coalescing interval. Schema 1 decorations are migrated from display labels to physical key codes. Schema 2 validates ranges, key identifiers, image size and image dimensions. Imported application references contain optional bundle IDs with paths as fallback. Invalid local settings are preserved, and importing a replacement makes a backup first.

## Updates

The app embeds Sparkle when enabled by the build script. Distribution builds provide a public signing key and use the Pages appcast. Unchannelled items are stable updates. Pre-release opt-in also allows items on the `prerelease` channel. See [Sparkle’s channel documentation](https://sparkle-project.org/documentation/publishing/).
