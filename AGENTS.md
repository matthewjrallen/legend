# Repository guidance

- Keep Legend a visual reference and modifier remapper; never add shortcut execution, launchers, macros, or automation.
- Input handling must be local, narrowly scoped, and must not capture or log typed text.
- Use public macOS APIs, SwiftUI for UI and AppKit for system integration.
- Validate OS availability against the SDK and document hardware-dependent checks.
- Preserve user configuration with explicit schema migrations and atomic writes.
- Keep signing keys, certificates, and update private keys out of git.
