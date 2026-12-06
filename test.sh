#!/bin/bash
# Silent offline test suite: deterministic Swift core tests + Python build/signing/generator fixtures.
set -euo pipefail
cd "$(dirname "$0")"

build_root="$HOME/Library/Developer/Projects/WhiskersAndWings"
scratch="$build_root/Build/TestIntermediates.noindex"

export CLANG_MODULE_CACHE_PATH="$build_root/Cache/clang"
export SWIFT_MODULECACHE_PATH="$CLANG_MODULE_CACHE_PATH"
mkdir -p "$CLANG_MODULE_CACHE_PATH" "$build_root/Cache/swiftpm"

swift test \
    --scratch-path "$scratch" \
    --cache-path "$build_root/Cache/swiftpm" \
    --disable-sandbox

python3 -m unittest discover -s Tests -p "test_*.py" -v
