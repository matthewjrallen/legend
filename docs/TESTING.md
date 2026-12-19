# Testing Legend

Run `scripts/test.sh` with the macOS Command Line Tools. The automated tests exercise layer transitions, physical modifier tracking, fast and repeated shortcuts, tap outcomes, modifier flag preservation, physical key identifiers, and configuration round-trip, migration and validation. They do not require keyboard permissions.

## Isolated testing build

`LEGEND_TEST_BUILD=1 LEGEND_NATIVE_ONLY=1 scripts/build-app.sh` produces `dist/Legend Testing.app` (ad hoc signed). The bundle ID is separate; grant its own Accessibility permission and, if using Caps Lock, Input Monitoring. On first launch it reads a copy of the production settings but writes to `~/Library/Application Support/Legend Testing/config.json`, never the installed app’s file. Quit installed Legend and other overlapping remappers before testing. Launch-at-login and Sparkle are disabled in this build. Use the hardware checklist below; automated tests do not exercise physical HID delivery, event posting, permission dialogs, actual application shortcut behaviour or panel focus on a live desktop.

## Physical Mac checklist

Use the installed app on both the MacBook and iMac. Record the macOS version, keyboard type, and any remapper enabled in the background.

| Area | Check |
| --- | --- |
| Basic remapping | Try Right Option with a registered global shortcut in Alfred or another app. Try a shortcut with a decoration and a shortcut without one. Try a punctuation or arrow shortcut. Repeat with Shift excluded. |
| Modifier sides | Hold both left and right Option, activate the Right Option trigger, then release only Right Option. Confirm Left Option is still active. Repeat with Command and Control triggers. Try holding Shift independently and releasing the trigger before it. |
| Tap | Try Do Nothing, Original Modifier and Escape. A long hold and a chord should produce no tap. With Caps Lock, check Do Nothing and Escape only. |
| Caps Lock | Grant Input Monitoring. Test a quick chord, a held overlay, repeated chords, unplugging during a hold, and reconnecting. Inspect normal typing and the LED after pause or quit. |
| Overlay | Tap a shortcut immediately, then verify no overlay appears. Hold until it appears, keep holding for at least 15 seconds, press a shortcut and verify the overlay dismisses immediately without blocking it. Release all modifiers before starting another hold. Verify the keyboard spans the selected display. The active app should keep focus throughout. Verify Reduce Motion, light and dark modes, and visual overlay off. |
| Standard layers | In Keyboard enable ⌘, ⇧⌘, ⌥, ⌥⇧ and ⌥⌘ with different delays. Manually decorate Space for Alfred, Siri, Siri Screenshot and ChatGPT, and V for Pastry as appropriate. Keep Hyperkey + 1 and + 2 distinct. Verify disabled layers never appear, rapid shortcuts pass unchanged, and holding an enabled chord shows the correct keyboard. Add and release modifiers to switch directly without a flash; visit a disabled intermediate layer and verify it hides, then waits for the next enabled layer’s delay. Test all 15 physical combinations using the non-trigger side; in particular, all four physical modifiers are distinct from Hyperkey. |
| Exclusions | Add a foreground app in Appearance and hold each enabled layer there, including Hyperkey; no overlay should show, and remapping/shortcuts must continue. Change foreground app before or after the delay and verify suppression. Remove the exclusion and repeat. |
| Icon-only overlay | Enable larger icons in General. Confirm key legends stay visible and action labels are hidden, including on text-only keys. Check that holding either Shift key reveals action labels and dims their icons with Include Shift both on and off. Hold Shift before invoking Hyperkey, then try pressing it after the overlay appears and releasing it while Hyperkey remains held. |
| Displays and Spaces | Try a full-screen app, a different Space, and two displays. Verify pointer and main display selection. Review the active window fallback for an app with no visible windows. |
| Recovery | Test sleep, wake, display sleep, screen lock, unlock, and keyboard reconnection. Revoke the needed permission from System Settings while Legend runs, restore it, and recheck status. Quit, pause, and change triggers mid-hold. Verify subsequent typing has no stuck modifiers. |
| Background operation | Turn off both icons and close Settings. Run a shortcut. Reopen Legend via Spotlight and Finder and confirm one Settings window. Register at login from Applications and test after signing out. |
| Icons and portability | Add an app icon to empty and whitespace-only labels; verify the localized bundle display name is used. Change the label and select another app; verify the custom label is kept. Selecting an SF Symbol or custom image must not fill an empty label. Add an app icon with two different badges on separate keys, an SF Symbol, and an imported image. Export, move or rename the original image, then import on another Mac. Check missing app placeholders and confirm no shortcuts were assigned by editing. |
| Distribution | Check the Developer ID signature, notarization ticket, mounted DMG, and drag to Applications. Verify a new pre-release is offered with the pre-release channel selected and omitted on stable. |
