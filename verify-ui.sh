#!/bin/bash
# Offscreen macOS UI snapshot + Vision OCR gate using the external build root.
set -euo pipefail
cd "$(dirname "$0")"

build_root="$HOME/Library/Developer/Projects/WhiskersAndWings"
build_dir="$build_root/Build/ProductUI.noindex"
out_dir="${1:-$build_root/Build/ProductUISnapshots}"
clang_cache="$build_root/Cache/clang"
mkdir -p "$build_dir" "$out_dir" "$clang_cache"
cp Sources/WhiskersCore/Resources/curated_campaign.json "$build_dir/curated_campaign.json"

export CLANG_MODULE_CACHE_PATH="$clang_cache"
export SWIFT_MODULECACHE_PATH="$clang_cache"

clang -c -std=c11 -O2 \
    -I Sources/WhiskersAudioDSP/include \
    Sources/WhiskersAudioDSP/WhiskersAudioDSP.c \
    -o "$build_dir/WhiskersAudioDSP.o"

core_sources=(Sources/WhiskersCore/*.swift)
app_sources=()
for src in Sources/WhiskersAndWings/*.swift; do
    if [ "$(basename "$src")" = "WhiskersAndWingsApp.swift" ]; then
        continue
    fi
    app_sources+=("$src")
done

swiftc -DDEBUG -enable-testing \
    -emit-library -static -emit-module \
    -module-name WhiskersCore \
    -module-cache-path "$clang_cache" \
    -o "$build_dir/libWhiskersCore.a" \
    -emit-module-path "$build_dir/WhiskersCore.swiftmodule" \
    "${core_sources[@]}"

swiftc -DDEBUG -parse-as-library \
    -I Sources/WhiskersAudioDSP/include \
    -I "$build_dir" \
    -L "$build_dir" \
    -lWhiskersCore \
    -module-cache-path "$clang_cache" \
    -framework AppKit \
    -framework SwiftUI \
    -framework Vision \
    -framework AVFoundation \
    "$build_dir/WhiskersAudioDSP.o" \
    "${app_sources[@]}" \
    Tests/ProductUI.swift \
    -o "$build_dir/ProductUI"

"$build_dir/ProductUI" "$out_dir"
printf 'Verified UI snapshots: %s\n' "$out_dir"
