#!/bin/bash
# No Apple ID or signing is required for an iOS Simulator build.
set -euo pipefail
cd "$(dirname "$0")"

python3 generate_project.py
derived="$HOME/Library/Developer/Projects/WhiskersAndWings/Build/Simulator"
mkdir -p "$derived"

xcodebuild -project WhiskersAndWings.xcodeproj -scheme WhiskersAndWings -configuration Debug \
    -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath "$derived" CODE_SIGNING_ALLOWED=NO build \
    > "$derived/build.log" 2>&1 || { tail -80 "$derived/build.log"; exit 1; }

echo 'iOS Simulator build succeeded.'
if [ "${1:-}" = '--build-only' ]; then
    exit 0
fi

device_id="${1:-}"
if [ -z "$device_id" ]; then
    xcrun simctl list devices available
    echo 'Run with an iPhone or iPad simulator UUID from the list above.'
    exit 0
fi

boot_state=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
devices = [d for group in json.load(sys.stdin)["devices"].values() for d in group]
device = next((d for d in devices if d["udid"] == sys.argv[1]), None)
if device is None:
    sys.exit("Selected simulator is unavailable.")
print(device["state"])
' "$device_id")

if [ "$boot_state" != 'Booted' ]; then
    xcrun simctl boot "$device_id"
fi
xcrun simctl bootstatus "$device_id" -b
open -a Simulator --args -CurrentDeviceUDID "$device_id"
xcrun simctl install "$device_id" "$derived/Build/Products/Debug-iphonesimulator/WhiskersAndWings.app"
xcrun simctl launch "$device_id" local.whiskersandwings.app
