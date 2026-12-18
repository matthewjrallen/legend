#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

output=${LEGEND_OUTPUT_DIR:-dist}
app="$output/Legend.app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
name="Legend-$version.dmg"
work=$(mktemp -d "$output/.legend-dmg.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/volume"
codesign --verify --deep --strict "$app"
ditto "$app" "$work/volume/Legend.app"
ln -s /Applications "$work/volume/Applications"
hdiutil create -quiet -fs HFS+ -volname "Legend $version" -srcfolder "$work/volume" -format UDZO "$work/$name"
if [[ -n ${APPLE_SIGNING_IDENTITY:-} && "$APPLE_SIGNING_IDENTITY" != '-' ]]; then
    codesign --force --timestamp --sign "$APPLE_SIGNING_IDENTITY" "$work/$name"
    if [[ -n ${APPLE_NOTARY_PROFILE:-} ]]; then
        xcrun notarytool submit "$work/$name" --keychain-profile "$APPLE_NOTARY_PROFILE" --wait
        xcrun stapler staple "$work/$name"
        xcrun stapler validate "$work/$name"
    fi
fi
hdiutil verify -quiet "$work/$name"
mv "$work/$name" "$output/$name"
echo "Built $output/$name"
