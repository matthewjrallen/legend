# Changelog

## 1.3.0

- Opening any overlay layer now requires a quick tap followed by a second press and hold of the same modifier or chord.
- Clicking, dragging, scrolling or pressing a key cancels the overlay gesture and dismisses a visible overlay.

## 1.2.0

- Added 15 standard modifier-combination reference layers alongside Hyperkey, each with its own keyboard decorations, enablement and hold delay.
- Added a layer selector and instant in-place transitions between enabled overlays. Pressing a normal key dismisses the reference without affecting the shortcut.
- Added foreground application exclusions for automatic overlays.
- Auto-fill blank labels from application bundle display names without replacing custom labels.
- Migrate existing keyboards, delays and visibility preferences to schema 3; standard layers start disabled.
- Added a separate, updater-free testing bundle with isolated settings.

## 1.1.0

- Enabled Sparkle updates with a dedicated EdDSA key and a GitHub Pages feed at legend.matthewallen.me.
- Added a project website and refreshed the GitHub README.

## 1.0.0

- Added system-wide Hyperkey remapping with selectable triggers, optional Shift, tap behaviour, and temporary pause.
- Added a full-width, nonactivating keyboard overlay with bolder keycaps, key height controls, and no timeout while Hyperkey is held.
- Enlarged Settings and kept decoration controls visible below the keyboard.
- Added a larger icon mode that keeps key legends visible and reveals action labels while Shift is held.
- Added UK ISO and US ANSI editing, labels, application and custom image icons, SF Symbols, and action badges.
- Added setup, permission diagnostics, login item integration, independent Dock and menu bar visibility, and portable settings.
- Added universal Command Line Tools builds, a DMG script, and a release workflow for signed Sparkle updates.
