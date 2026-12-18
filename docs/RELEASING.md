# Releasing Legend

## Local development DMG

`scripts/build-app.sh` and `scripts/package-dmg.sh` use the macOS Command Line Tools. The local DMG includes an ad hoc signed app for testing. Developer ID signing and notarization require Apple credentials. A GitHub release with a local-testing DMG does not seed the Sparkle appcast. Use the next version and build number for the first notarized release.

## GitHub configuration

The Pages source for `matthewjrallen/legend` is **GitHub Actions**. The appcast uses the repository’s inherited Pages domain directly over HTTPS. Create a `release` environment and enable required reviewers if desired. The workflow runs by manual dispatch from `main`; dispatch it after reviewing the release pull request and completing the physical Mac checklist.

Set these environment variables in GitHub:

- `APPLE_SIGNING_IDENTITY` is the full Developer ID Application identity.
- `SPARKLE_PUBLIC_KEY` is the public EdDSA key from Sparkle's `generate_keys` tool.

Set these environment secrets:

- `APPLE_CERTIFICATE` is the base64 encoded Developer ID Application P12.
- `APPLE_CERTIFICATE_PASSWORD` protects the P12.
- `APPLE_ID`, `APPLE_TEAM_ID`, and `APPLE_NOTARY_PASSWORD` allow `notarytool` to submit the app and DMG. Use an app-specific password.
- `SPARKLE_PRIVATE_KEY` is the private key exported for CI. Keep a private backup separate from GitHub.

Never put signing credentials in Git. Use the same Sparkle public key in every update until a documented key rotation.

## Publish

1. Increment `CFBundleVersion` monotonically in `Resources/Info.plist`. Set the matching marketing version and add `docs/releases/<version>.md`.
2. Use a `release/<version>` branch and merge its reviewed PR to `main`.
3. Dispatch **Publish an approved release** with that version and the intended channel. Version 0.1.0 must stay a pre-release.
4. Verify the GitHub release assets and Pages deployment. The workflow notarizes both the app and installer, signs the ZIP for Sparkle, retains earlier appcast entries, and deploys `https://matthewallen.me/legend/appcast.xml`.
5. If release creation succeeds but Pages deployment fails, rerun only the failed deploy job. The release also stores a copy of the generated appcast for recovery.

The pre-release channel includes stable items as well. Choose the update channel in About settings.

See [Sparkle publishing documentation](https://sparkle-project.org/documentation/publishing/) for update signature and channel details.
