#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

bundle_id="${BUBBLEPOP_BUNDLE_ID:-local.bubblepop.app}"
build_root="$HOME/Library/Developer/Projects/BubblePop"
scratch="$build_root/Build/Intermediates.noindex"
app="$build_root/Build/Products/Release/BubblePop.app"

export CLANG_MODULE_CACHE_PATH="$build_root/Cache/clang"
export SWIFT_MODULECACHE_PATH="$CLANG_MODULE_CACHE_PATH"
mkdir -p "$CLANG_MODULE_CACHE_PATH" "$build_root/Cache/swiftpm"

swift build -c release \
    --scratch-path "$scratch" \
    --cache-path "$build_root/Cache/swiftpm" \
    --disable-sandbox

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$scratch/release/BubblePop" "$app/Contents/MacOS/BubblePop"
cp macOS-Info.plist "$app/Contents/Info.plist"
if [ "$bundle_id" != "local.bubblepop.app" ]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $bundle_id" "$app/Contents/Info.plist"
fi
cp PrivacyInfo.xcprivacy "$app/Contents/Resources/PrivacyInfo.xcprivacy"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
fi

xattr -cr "$app"
if [ -n "${BUBBLEPOP_SIGNING_IDENTITY:-}" ]; then
    codesign --force --sign "$BUBBLEPOP_SIGNING_IDENTITY" "$app"
    python3 Tests/check_signing.py "$app"
else
    codesign --force --sign - "$app"
    python3 Tests/check_signing.py "$app" --basic
fi
printf 'Built: %s\n' "$app"
