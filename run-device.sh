#!/bin/bash
# Build, verify, install, and launch on an explicitly selected physical iPhone or iPad.
set -euo pipefail
cd "$(dirname "$0")"

if [ "$#" -eq 0 ]; then
    xcrun devicectl list devices --timeout 30
    echo 'Usage: bash run-device.sh DEVICE_ID TEAM_ID UNIQUE_BUNDLE_ID'
    echo 'If your device is missing, unlock it, trust this Mac, and enable Developer Mode.'
    exit 0
fi
if [ "$#" -ne 3 ]; then
    echo 'Expected: DEVICE_ID TEAM_ID UNIQUE_BUNDLE_ID' >&2
    exit 2
fi

device_id="$1"
team_id="$2"
bundle_id="$3"

python3 generate_project.py
derived="$HOME/Library/Developer/Projects/WhiskersAndWings/Build/Device"
mkdir -p "$derived"

xcodebuild -project WhiskersAndWings.xcodeproj -scheme WhiskersAndWings -configuration Release \
    -destination "id=$device_id" -derivedDataPath "$derived" \
    -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
    "DEVELOPMENT_TEAM=$team_id" "WHISKERS_APP_BUNDLE_IDENTIFIER=$bundle_id" \
    build 2>&1 | tee "$derived/build.log"

app_bundle="$derived/Build/Products/Release-iphoneos/WhiskersAndWings.app"
python3 Tests/check_signing.py "$app_bundle"
xcrun devicectl device install app --device "$device_id" "$app_bundle" --timeout 120
xcrun devicectl device process launch --device "$device_id" "$bundle_id" --timeout 30
