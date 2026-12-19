# Releasing Legend

Legend uses a universal Swift Package Manager build with the macOS Command Line Tools. The distribution app is ad hoc signed. Sparkle verifies each update ZIP with Legend’s EdDSA key, independently of Apple Developer ID and notarization.

## GitHub configuration

GitHub Pages uses GitHub Actions and the custom domain `legend.matthewallen.me`. Its CNAME targets `matthewjrallen.github.io`. Leave HTTPS enabled once GitHub issues the certificate.

The release environment has a secret named `SPARKLE_PRIVATE_KEY`. Its matching public key is in `Resources/Info.plist`. The original key is in the maintainer’s macOS Keychain under the Sparkle account `com.matthewjrallen.legend`. Keep a private backup. Never commit the private key or replace the public key casually.

## Publish

1. Increase `CFBundleVersion` and update `CFBundleShortVersionString` in `Resources/Info.plist`. Add `docs/releases/<version>.md`.
2. Merge the reviewed release pull request to `main`.
3. Dispatch **Publish an approved release** on `main`. Set the version and select the appropriate channel.
4. Verify the DMG and the [HTTPS appcast](https://legend.matthewallen.me/appcast.xml). The workflow signs and verifies the ZIP, attaches the assets to the release, and deploys the accumulated feed and website.
5. If asset publication succeeds but Pages deployment fails, rerun the failed deployment job. Each release retains its generated appcast as a recovery asset.

To correct release notes for an already published version, update its file in `docs/releases` and run the same workflow with the current version and **Refresh the live release notes without publishing a new build** selected. The workflow embeds the notes in the live appcast and preserves the existing update archives.

To test a local build with the updater, run `LEGEND_WITH_SPARKLE=1 scripts/build-app.sh`. A standard development build omits Sparkle. For a separate local QA app, run `LEGEND_TEST_BUILD=1 LEGEND_NATIVE_ONLY=1 scripts/build-app.sh`; this does not modify the production bundle identifier, Sparkle key or release workflow. Early manual-testing builds before 1.1.0 require a manual install of a Sparkle-enabled release before they can receive automatic updates.

See [Sparkle’s publishing guide](https://sparkle-project.org/documentation/publishing/).
