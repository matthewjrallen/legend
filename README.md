# Legend

Legend turns a physical modifier into Hyperkey and shows a keyboard reference for shortcuts you already use. Right Option maps to Control, Option, Shift and Command by default. Alfred, Shotbolt, Antinote, macOS, and other applications continue to handle their shortcuts.

## Install and set up

1. Get the latest version from [GitHub Releases](https://github.com/matthewjrallen/legend/releases). Check its release notes for Developer ID and notarization status. You can also build the DMG locally using the steps below.
2. Drag Legend to Applications and open it. Pause any other remapper that uses the same key.
3. Choose a trigger in setup or Hyperkey settings. Grant **Accessibility** when prompted. For **Caps Lock**, grant **Input Monitoring** as well. Recheck the status in Legend after granting access.
4. Try one of your existing shortcuts, then hold the trigger for one second to see the keyboard.

Hyperkey settings let you omit Shift or temporarily pause remapping. A short tap can do nothing, replay the original modifier, or send Escape. Caps Lock supports do nothing and Escape. You can turn the visual overlay off independently.

## Decorate the keyboard

Open Keyboard settings, choose UK ISO or US ANSI, and click a key. Enter a label and choose an SF Symbol, an installed app icon, an app icon with a small badge, or a custom image. Decorations follow physical positions. The symbol picker supports search, favourites, and recently used symbols. Enter an exact supported symbol name to use a symbol outside the curated catalogue.

Use **Copy Decoration** and **Paste Decoration** to repeat a design. **Preview Overlay** shows the current keyboard for four seconds. The overlay spans the selected display and stays visible until Hyperkey is released. Appearance settings control hold delay, key height, opacity, display, and visible sections. In General, enable **Show larger icons in the overlay** to keep key legends visible while hiding action labels. Hold either Shift key to reveal the action labels over dimmed icons.

To run Legend in the background, turn off the menu bar and Dock icons in General. Reopen its Settings by opening the running app from Spotlight, Alfred, Finder or Applications. Closing Settings leaves remapping active.

## Privacy and portability

Legend handles keyboard event types, modifier flags, and the selected physical trigger locally. It does not read event text, keep a keystroke history, or transmit input. It stores visual preferences in `~/Library/Application Support/Legend/config.json`. Automatic updates fetch the appcast in a configured distribution build.

Advanced settings import and export that configuration as versioned JSON. Custom image icons are stored as small PNG copies inside the configuration. Application icons are resolved by bundle identifier, with the recorded path as a fallback. Apps missing on the destination Mac and unsupported symbols display placeholders. Launch at login is set separately through macOS.

## Build from source

Use the **macOS Command Line Tools** with Swift 6.2 or newer and the macOS 26 SDK or newer. Legend follows Lookout's Swift Package Manager build, with separate Apple Silicon and Intel compilation and `lipo` to assemble a universal app.

```sh
scripts/test.sh
scripts/build-app.sh
scripts/package-dmg.sh
```

Outputs are `dist/Legend.app` and `dist/Legend-1.0.0.dmg`. The default build uses ad hoc signing for local development. Use `LEGEND_NATIVE_ONLY=1` for a host-only build. Use `LEGEND_WITH_SPARKLE=1` to include pinned Sparkle 2.10.1. The script can reuse an extracted package from `LEGEND_SPARKLE_DIR`, for example Lookout's cached Sparkle artifact.

## Compatibility and known limitations

- Legend targets macOS 14 and later. On macOS 26 and later, the overlay uses Liquid Glass. Earlier versions use a native material.
- Caps Lock is the most hardware-dependent trigger. The event tap suppresses its logical toggle within the current session while IOKit observes the physical key. LED behaviour and event ordering can vary. Test Caps Lock on each keyboard before relying on it.
- Secure Input can pause remapping, and synthetic events may be ignored by some apps. macOS media keys that do not send F-key events retain their hardware behaviour.
- Active window display selection uses visible window geometry and falls back to the pointer screen when unavailable. Full-screen visibility remains subject to macOS space and window rules.
- Map overlapping keys in one remapper at a time. Legend warns about running Hyperkey and Karabiner-Elements processes where it can identify them.

See [TESTING.md](docs/TESTING.md) for the physical keyboard checks and [RELEASING.md](docs/RELEASING.md) for GitHub Pages, Sparkle, signing, and notarization setup. [MIT licence](LICENSE).
