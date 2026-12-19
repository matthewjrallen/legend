#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/swift-environment.sh

output=${LEGEND_OUTPUT_DIR:-dist}
signing=${APPLE_SIGNING_IDENTITY:--}
configuration=${LEGEND_CONFIGURATION:-release}
testing=${LEGEND_TEST_BUILD:-0}
app_name=Legend
if [[ "$testing" == 1 ]]; then
    # A distinct bundle and config directory, with no updater or login registration.
    [[ ${LEGEND_WITH_SPARKLE:-0} != 1 ]]
    app_name="Legend Testing"
fi
[[ "$configuration" == debug || "$configuration" == release ]]
mkdir -p "$output"
work=$(mktemp -d "$output/.legend-app.XXXXXX")
trap 'rm -rf "$work"' EXIT
app="$work/$app_name.app"
contents="$app/Contents"
mkdir -p "$contents"/{MacOS,Resources}
build=(swift build --disable-sandbox --build-system "$swift_engine" -c "$configuration"
    -Xswiftc -runtime-compatibility-version -Xswiftc none)
if [[ "$swift_engine" == swiftbuild ]]; then build+=(-debug-info-format none); fi

if [[ ${LEGEND_WITH_SPARKLE:-0} == 1 ]]; then
    sparkle=$(scripts/sparkle.sh)
    frameworks="$sparkle/Sparkle.xcframework/macos-arm64_x86_64"
    build+=(-Xswiftc -F -Xswiftc "$frameworks" -Xlinker -F -Xlinker "$frameworks"
        -Xlinker -rpath -Xlinker '@executable_path/../Frameworks')
fi

arches=(arm64 x86_64)
if [[ ${LEGEND_NATIVE_ONLY:-0} == 1 ]]; then arches=("$(uname -m)"); fi
slices=()
for arch in "${arches[@]}"; do
    "${build[@]}" --arch "$arch" --product Legend
    bin=$("${build[@]}" --arch "$arch" --show-bin-path)
    cp "$bin/Legend" "$work/Legend-$arch"
    slices+=("$work/Legend-$arch")
done
if [[ ${#slices[@]} == 1 ]]; then
    cp "${slices[0]}" "$contents/MacOS/Legend"
else
    lipo -create "${slices[@]}" -output "$contents/MacOS/Legend"
fi

cp Resources/Info.plist "$contents/Info.plist"
cp LICENSE "$contents/Resources/LICENSE.txt"
if [[ "$testing" == 1 ]]; then
    plutil -replace CFBundleIdentifier -string com.matthewjrallen.legend.testing "$contents/Info.plist"
    plutil -replace CFBundleName -string "Legend Testing" "$contents/Info.plist"
    plutil -insert CFBundleDisplayName -string "Legend Testing" "$contents/Info.plist"
    plutil -insert LegendTestingBuild -bool true "$contents/Info.plist"
    plutil -remove SUFeedURL "$contents/Info.plist"
fi
if [[ ${LEGEND_WITH_SPARKLE:-0} != 1 ]]; then
    plutil -remove SUPublicEDKey "$contents/Info.plist"
elif [[ -n ${SPARKLE_PUBLIC_KEY:-} ]]; then
    [[ ${LEGEND_WITH_SPARKLE:-0} == 1 && "$SPARKLE_PUBLIC_KEY" =~ ^[A-Za-z0-9+/]{43}=$ ]]
    plutil -replace SUPublicEDKey -string "$SPARKLE_PUBLIC_KEY" "$contents/Info.plist"
fi
swift scripts/draw-icons.swift "$work/artwork"
sips -s format icns "$work/artwork/Legend.png" --out "$contents/Resources/Legend.icns" >/dev/null
cp "$work/artwork/LegendMenu.png" "$contents/Resources/"
plutil -lint "$contents/Info.plist"

sign=(codesign --force --sign "$signing")
if [[ "$signing" != '-' ]]; then sign+=(--timestamp --options runtime); fi
if [[ -n ${frameworks:-} ]]; then
    embedded="$contents/Frameworks/Sparkle.framework"
    mkdir -p "$contents/Frameworks"
    ditto "$frameworks/Sparkle.framework" "$embedded"
    cp "$sparkle/LICENSE" "$contents/Resources/Sparkle-LICENSE.txt"
    "${sign[@]}" "$embedded/Versions/Current/Autoupdate"
    while IFS= read -r -d '' bundle; do "${sign[@]}" "$bundle"; done < <(
        find "$embedded/Versions" -depth -type d \( -name '*.app' -o -name '*.xpc' \) -print0
    )
    "${sign[@]}" "$embedded/Versions/Current"
fi
"${sign[@]}" "$app"
codesign --verify --deep --strict "$app"
if [[ -e "$output/$app_name.app" ]]; then mv "$output/$app_name.app" "$work/Previous.app"; fi
if ! mv "$app" "$output/$app_name.app"; then
    if [[ -e "$work/Previous.app" ]]; then mv "$work/Previous.app" "$output/$app_name.app"; fi
    exit 1
fi
lipo -archs "$output/$app_name.app/Contents/MacOS/Legend"
if [[ "$signing" == '-' ]]; then
    echo "Built $output/$app_name.app (ad hoc signed for local testing)."
else
    echo "Built $output/$app_name.app with Developer ID."
fi
