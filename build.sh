#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

bundle_id="${WHISKERS_BUNDLE_ID:-local.whiskersandwings.app}"
build_root="$HOME/Library/Developer/Projects/WhiskersAndWings"
scratch="$build_root/Build/Intermediates.noindex"
app="$build_root/Build/Products/Release/WhiskersAndWings.app"
staging="$app.staging"
previous="$app.previous"

cleanup() {
    rm -rf "$staging"
}
trap cleanup EXIT

export CLANG_MODULE_CACHE_PATH="$build_root/Cache/clang"
export SWIFT_MODULECACHE_PATH="$CLANG_MODULE_CACHE_PATH"
mkdir -p "$CLANG_MODULE_CACHE_PATH" "$build_root/Cache/swiftpm"

swift build -c release \
    --scratch-path "$scratch" \
    --cache-path "$build_root/Cache/swiftpm" \
    --disable-sandbox

rm -rf "$staging"
mkdir -p "$staging/Contents/MacOS" "$staging/Contents/Resources"
cp "$scratch/release/WhiskersAndWings" "$staging/Contents/MacOS/WhiskersAndWings"
cp macOS-Info.plist "$staging/Contents/Info.plist"
if [ "$bundle_id" != "local.whiskersandwings.app" ]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $bundle_id" "$staging/Contents/Info.plist"
fi
cp PrivacyInfo.xcprivacy "$staging/Contents/Resources/PrivacyInfo.xcprivacy"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$staging/Contents/Resources/AppIcon.icns"
fi
if [ -d Sources/WhiskersCore/Resources ]; then
    (
        shopt -s nullglob
        level_files=(Sources/WhiskersCore/Resources/*.json)
        if [ "${#level_files[@]}" -gt 0 ]; then
            cp "${level_files[@]}" "$staging/Contents/Resources/"
        fi
    )
fi
if [ -d Resources/Art ]; then
    mkdir -p "$staging/Contents/Resources/Art"
    (
        shopt -s nullglob
        art_files=(Resources/Art/*.png)
        if [ "${#art_files[@]}" -gt 0 ]; then
            cp "${art_files[@]}" "$staging/Contents/Resources/Art/"
        fi
    )
fi

find "$staging" -name '.DS_Store' -delete
xattr -cr "$staging"
if [ -n "${WHISKERS_SIGNING_IDENTITY:-}" ]; then
    codesign --force --options runtime --timestamp --sign "$WHISKERS_SIGNING_IDENTITY" "$staging"
    python3 Tests/check_signing.py "$staging"
else
    codesign --force --sign - "$staging"
    python3 Tests/check_signing.py "$staging" --basic
fi

rm -rf "$previous"
if [ -d "$app" ]; then
    mv "$app" "$previous"
fi
if mv "$staging" "$app"; then
    rm -rf "$previous"
else
    if [ -d "$previous" ]; then
        mv "$previous" "$app"
    fi
    exit 1
fi

printf 'Built: %s\n' "$app"
