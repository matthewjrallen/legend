<div align="center">
  <img src="docs/assets/legend.png" alt="" width="112">
  <h1>Legend</h1>
  <p><strong>A Hyperkey for macOS, with a visual guide to your shortcuts.</strong></p>
  <p>
    <a href="https://github.com/matthewjrallen/legend/releases/latest"><strong>Download Legend</strong></a>
    · <a href="https://legend.matthewallen.me/">Website</a>
    · <a href="LICENSE">MIT licence</a>
  </p>
  <p>macOS 14+ · Apple Silicon and Intel</p>
</div>

Legend maps a physical modifier to **Hyperkey**. Tap and release it, then quickly press it again and hold to see a keyboard you can decorate with the shortcuts you already use in Alfred, Shotbolt, Antinote, or macOS. Enabled standard modifier combinations use the same gesture. Your existing apps continue to handle their shortcuts. Use the other side of the Hyperkey trigger for normal shortcuts.

<p align="center">
  <img src="docs/assets/keyboard-preview.png" alt="Legend keyboard in larger icon mode, with the Shift-revealed action labels shown underneath." width="880">
</p>

## Get started

1. Download the DMG from [GitHub Releases](https://github.com/matthewjrallen/legend/releases/latest) and drag Legend into Applications. See the release notes for the build’s signing status.
2. Open Legend and grant **Accessibility** permission. The Caps Lock trigger also needs **Input Monitoring**.
3. Press **Right Option** with a shortcut you already use. By default, Legend sends **⌃⌥⇧⌘**. You can change the trigger or omit Shift in **Settings → Hyperkey**.
4. Tap the trigger, then press it again quickly and hold for a second to open the overlay. In **Settings → Keyboard**, select UK ISO or US ANSI and choose the Hyperkey or standard modifier layer, then click a key to decorate it. Standard layers are disabled initially. Enable the ones you want.

## Make it yours

| Feature | What you can do |
| --- | --- |
| Keyboard editor | Configure each of 16 independent layers. Choose app icons to auto-fill blank labels, or use SF Symbols, badges and custom images. |
| Overlay | Choose the display, per-layer delay, key height, visible sections and excluded apps. In larger icon mode, hold physical Shift to reveal Hyperkey labels; standard layers show icons and labels together. |
| Background operation | Turn off both the Dock and menu bar icons. Open Legend from Spotlight, Alfred, or Applications to get back to Settings. |
| Portability | Import or export your keyboard and settings, including custom images. |

## Updates and privacy

Install the Sparkle-enabled build of **1.1.0 or later** manually once if you are using the 1.0.0 testing build. Use **Settings → About → Check for Updates** for later releases. Legend verifies update archives with its EdDSA key. The [appcast](https://legend.matthewallen.me/appcast.xml) is hosted on GitHub Pages.

Keyboard processing stays on your Mac. Legend does not store typed text or a keystroke history. Local settings live in `~/Library/Application Support/Legend/config.json`. Secure Input can pause remapping, and Caps Lock behaviour can vary by keyboard.

## Build from source

Use the macOS Command Line Tools with Swift 6.2+ and the macOS 26 SDK or later.

```sh
scripts/test.sh
scripts/build-app.sh
scripts/package-dmg.sh
```

The universal app and DMG are written to `dist/`. Set `LEGEND_WITH_SPARKLE=1` to embed Sparkle. For an isolated app that does not overwrite installed Legend, use `LEGEND_TEST_BUILD=1 LEGEND_NATIVE_ONLY=1 scripts/build-app.sh`. Quit the installed app before testing and grant the test bundle its own permissions. See the [release guide](docs/RELEASING.md), [manual test checklist](docs/TESTING.md), and [changelog](CHANGELOG.md).
