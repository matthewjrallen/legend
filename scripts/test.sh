#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/swift-environment.sh

options=(--disable-sandbox --disable-xctest --build-system "$swift_engine")
developer=$(xcode-select -p)
macros="$developer/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
if [[ "$developer" == */CommandLineTools && -f "$macros" ]]; then
    options+=(-Xswiftc -Xfrontend -Xswiftc -load-plugin-library -Xswiftc -Xfrontend -Xswiftc "$macros")
fi
swift test "${options[@]}" "$@"
