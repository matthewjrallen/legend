# Source from the repository root.
export CLANG_MODULE_CACHE_PATH="$PWD/.build/clang-module-cache"
export SWIFT_MODULECACHE_PATH="$PWD/.build/swift-module-cache"
mkdir -p "$CLANG_MODULE_CACHE_PATH" "$SWIFT_MODULECACHE_PATH"
swift_engine=swiftbuild
if [[ $(swift build --help) != *swiftbuild* ]]; then
    swift_engine=native
fi
