#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=2.10.1
checksum=4c2e48a3e50ebcc2c88a58a4c7264a1a99c3c31857ce754357afb9cdb323022a
target="$PWD/.build/sparkle-$version"
if [[ -n ${LEGEND_SPARKLE_DIR:-} ]]; then
    cd "$LEGEND_SPARKLE_DIR"
    test -d Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework
    pwd
    exit
fi
if [[ ! -d "$target/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework" ]]; then
    mkdir -p .build
    work=$(mktemp -d "$PWD/.build/sparkle-download.XXXXXX")
    trap 'rm -rf "$work"' EXIT
    curl --fail --location --silent --show-error --retry 2 \
        "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-for-Swift-Package-Manager.zip" \
        --output "$work/Sparkle.zip"
    printf '%s  %s\n' "$checksum" "$work/Sparkle.zip" | shasum -a 256 -c >&2
    ditto -x -k "$work/Sparkle.zip" "$work/payload"
    mv "$work/payload" "$target"
fi
printf '%s\n' "$target"
