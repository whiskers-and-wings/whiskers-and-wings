#!/bin/bash
# Build, verify, and optionally upload an iOS TestFlight archive under the external build root.
# Auth options:
#   - Static API key: set ASC_KEY_PATH, ASC_KEY_ID, and ASC_ISSUER_ID
#   - Ephemeral pass-backed API key: set ASC_PASS_PREFIX (reads <prefix>-key-id, <prefix>-issuer-id,
#     and <prefix>-private-key; writes AuthKey_<ID>.p8 to a 0700/0600 temp dir cleaned up on exit)
#     with optional ASC_PASS_BIN (defaults to `pass`)
#   - Xcode account auth: leave all ASC_* variables unset
set -euo pipefail
cd "$(dirname "$0")"

ephemeral_key_dir=""
cleanup_ephemeral_key() {
    if [ -n "${ephemeral_key_dir:-}" ] && [ -d "$ephemeral_key_dir" ]; then
        rm -rf "$ephemeral_key_dir"
    fi
}
trap cleanup_ephemeral_key EXIT
trap 'cleanup_ephemeral_key; exit 130' INT
trap 'cleanup_ephemeral_key; exit 143' TERM

upload=0
if [ "${1:-}" = "--upload" ]; then
    upload=1
    shift
fi

if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
    echo 'Usage: bash archive-testflight.sh [--upload] TEAM_ID BUNDLE_ID [BUILD_NUMBER]' >&2
    echo 'Example: bash archive-testflight.sh --upload TEAMID1234 com.example.whiskersandwings 1' >&2
    exit 2
fi

team_id="$1"
bundle_id="$2"
build_number="${3-1}"

if [[ ! "$build_number" =~ ^[0-9]+(\.[0-9]+){0,2}$ ]]; then
    echo "FAIL: Invalid BUILD_NUMBER '$build_number' (expected 1-3 dot-separated numeric components, e.g. 1 or 1.2.3)" >&2
    exit 2
fi

asc_pass_prefix="${ASC_PASS_PREFIX:-}"
asc_pass_bin="${ASC_PASS_BIN:-}"

asc_set_count=0
[ -n "${ASC_KEY_PATH:-}" ] && asc_set_count=$((asc_set_count + 1))
[ -n "${ASC_KEY_ID:-}" ] && asc_set_count=$((asc_set_count + 1))
[ -n "${ASC_ISSUER_ID:-}" ] && asc_set_count=$((asc_set_count + 1))
if [ -n "$asc_pass_prefix" ] && [ "$asc_set_count" -ne 0 ]; then
    echo "FAIL: Do not mix ASC_PASS_PREFIX with ASC_KEY_PATH, ASC_KEY_ID, or ASC_ISSUER_ID." >&2
    exit 2
fi
if [ -z "$asc_pass_prefix" ] && [ -n "$asc_pass_bin" ]; then
    echo "FAIL: ASC_PASS_BIN requires ASC_PASS_PREFIX." >&2
    exit 2
fi
if [ "$asc_set_count" -ne 0 ] && [ "$asc_set_count" -ne 3 ]; then
    echo "FAIL: Set all three of ASC_KEY_PATH, ASC_KEY_ID, and ASC_ISSUER_ID (or ASC_PASS_PREFIX, or none for Xcode account auth)." >&2
    exit 2
fi

resolve_realpath() {
    local target="$1"
    local hops=0
    local dir base link
    while true; do
        if [ "$target" = "/" ]; then
            printf '/\n'
            return 0
        fi
        dir="$(dirname "$target")"
        base="$(basename "$target")"
        if [ -d "$dir" ]; then
            dir="$(cd -P "$dir" && pwd -P)"
            if [ "$dir" = "/" ]; then
                target="/$base"
            else
                target="$dir/$base"
            fi
        fi
        if [ -L "$target" ]; then
            hops=$((hops + 1))
            if [ "$hops" -gt 20 ]; then
                echo "FAIL: Too many symlink hops resolving ASC_KEY_PATH." >&2
                return 1
            fi
            link="$(readlink "$target")"
            case "$link" in
                /*) target="$link" ;;
                *)
                    if [ "$dir" = "/" ]; then
                        target="/$link"
                    else
                        target="$dir/$link"
                    fi
                    ;;
            esac
            continue
        fi
        if [ -d "$target" ]; then
            (cd -P "$target" && pwd -P)
        else
            printf '%s\n' "$target"
        fi
        return 0
    done
}

repo_root="$(pwd -P)"
auth_args=()
if [ -n "$asc_pass_prefix" ]; then
    if [[ "$asc_pass_prefix" == /* ]] || [[ "$asc_pass_prefix" == *".."* ]] || [[ "$asc_pass_prefix" =~ [[:space:]] ]]; then
        echo "FAIL: Invalid ASC_PASS_PREFIX '$asc_pass_prefix' (must be a relative path with no '..' or whitespace)." >&2
        exit 2
    fi
    pass_cmd="${asc_pass_bin:-pass}"
    if ! command -v "$pass_cmd" >/dev/null 2>&1; then
        echo "FAIL: Password store command '$pass_cmd' not found." >&2
        exit 2
    fi
    tmp_base="${TMPDIR:-/tmp}"
    tmp_base="${tmp_base%/}"
    [ -n "$tmp_base" ] || tmp_base="/tmp"
    resolved_tmp_base="$(resolve_realpath "$tmp_base")" || exit 2
    case "$resolved_tmp_base" in
        "$repo_root"/*|"$repo_root")
            echo "FAIL: TMPDIR must be outside the repository root ($repo_root) when using ASC_PASS_PREFIX." >&2
            exit 2
            ;;
    esac
    asc_key_id="$("$pass_cmd" show "${asc_pass_prefix}-key-id" | tr -d '\r\n' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
    asc_issuer_id="$("$pass_cmd" show "${asc_pass_prefix}-issuer-id" | tr -d '\r\n' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
    if [[ ! "$asc_key_id" =~ ^[A-Za-z0-9]+$ ]]; then
        echo "FAIL: Invalid key ID retrieved from ${asc_pass_prefix}-key-id." >&2
        exit 2
    fi
    if [[ ! "$asc_issuer_id" =~ ^[A-Za-z0-9-]+$ ]]; then
        echo "FAIL: Invalid issuer ID retrieved from ${asc_pass_prefix}-issuer-id." >&2
        exit 2
    fi
    ephemeral_key_dir="$(umask 077 && mktemp -d "${resolved_tmp_base}/whiskers-asc.XXXXXX")"
    chmod 700 "$ephemeral_key_dir"
    ephemeral_key_file="$ephemeral_key_dir/AuthKey_${asc_key_id}.p8"
    (umask 077 && "$pass_cmd" show "${asc_pass_prefix}-private-key" > "$ephemeral_key_file")
    chmod 600 "$ephemeral_key_file"
    if [ ! -s "$ephemeral_key_file" ] || ! tr -d '\r' < "$ephemeral_key_file" | grep -q '^-----BEGIN PRIVATE KEY-----$'; then
        echo "FAIL: Decrypted key from ${asc_pass_prefix}-private-key is missing or not a valid PEM private key." >&2
        exit 2
    fi
    auth_args=(
        -authenticationKeyPath "$ephemeral_key_file"
        -authenticationKeyID "$asc_key_id"
        -authenticationKeyIssuerID "$asc_issuer_id"
    )
elif [ "$asc_set_count" -eq 3 ]; then
    resolved_key_path="$(resolve_realpath "$ASC_KEY_PATH")" || exit 2
    case "$resolved_key_path" in
        "$repo_root"/*|"$repo_root")
            echo "FAIL: ASC_KEY_PATH must be stored outside the repository root ($repo_root)." >&2
            exit 2
            ;;
    esac
    auth_args=(
        -authenticationKeyPath "$ASC_KEY_PATH"
        -authenticationKeyID "$ASC_KEY_ID"
        -authenticationKeyIssuerID "$ASC_ISSUER_ID"
    )
fi

build_root="$HOME/Library/Developer/Projects/WhiskersAndWings/Build/TestFlight"
derived="$build_root/DerivedData"
archive="$build_root/WhiskersAndWings-b${build_number}.xcarchive"
export_dir="$build_root/Export-b${build_number}"
export_plist="$build_root/ExportOptions-b${build_number}.plist"

mkdir -p "$build_root" "$derived"
rm -rf "$archive" "$export_dir"

python3 generate_project.py \
    --team-id "$team_id" \
    --bundle-id "$bundle_id" \
    --build-number "$build_number"

xcodebuild \
    -project WhiskersAndWings.xcodeproj \
    -scheme WhiskersAndWings \
    -configuration Release \
    -sdk iphoneos \
    -destination 'generic/platform=iOS' \
    -derivedDataPath "$derived" \
    -archivePath "$archive" \
    -allowProvisioningUpdates \
    ${auth_args[@]+"${auth_args[@]}"} \
    "DEVELOPMENT_TEAM=$team_id" \
    "WHISKERS_APP_BUNDLE_IDENTIFIER=$bundle_id" \
    "CURRENT_PROJECT_VERSION=$build_number" \
    archive 2>&1 | tee "$build_root/archive-b${build_number}.log"

app_bundle="$archive/Products/Applications/WhiskersAndWings.app"
python3 Tests/check_signing.py "$app_bundle"

archived_info="$app_bundle/Info.plist"
if [ ! -f "$archived_info" ]; then
    echo "FAIL: Missing Info.plist in archived app bundle" >&2
    exit 1
fi

actual_bundle_id=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$archived_info")
actual_build_number=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$archived_info")
if [ "$actual_bundle_id" != "$bundle_id" ]; then
    echo "FAIL: Archived CFBundleIdentifier '$actual_bundle_id' does not match expected '$bundle_id'" >&2
    exit 1
fi
if [ "$actual_build_number" != "$build_number" ]; then
    echo "FAIL: Archived CFBundleVersion '$actual_build_number' does not match expected '$build_number'" >&2
    exit 1
fi

if [ ! -f "$app_bundle/PrivacyInfo.xcprivacy" ]; then
    echo "FAIL: Missing PrivacyInfo.xcprivacy in archived app bundle" >&2
    exit 1
fi

art_count=$(find "$app_bundle" -maxdepth 2 -name 'companion-*.png' | wc -l | tr -d ' ')
if [ "$art_count" -lt 18 ]; then
    echo "FAIL: Expected 18 bundled companion PNGs, found $art_count" >&2
    exit 1
fi
backdrop_count=$(find "$app_bundle" -maxdepth 2 -name 'backdrop-*.png' | wc -l | tr -d ' ')
if [ "$backdrop_count" -lt 3 ]; then
    echo "FAIL: Expected 3 bundled backdrop PNGs, found $backdrop_count" >&2
    exit 1
fi
if [ ! -f "$app_bundle/curated_campaign.json" ]; then
    echo "FAIL: Missing curated_campaign.json in archived app bundle" >&2
    exit 1
fi

organizer_day="$HOME/Library/Developer/Xcode/Archives/$(date +%Y-%m-%d)"
organizer_archive="$organizer_day/WhiskersAndWings b${build_number} $(date +%H.%M.%S).xcarchive"
mkdir -p "$organizer_day"
ditto "$archive" "$organizer_archive"

echo "Archived: $archive"
echo "Xcode Organizer copy: $organizer_archive"

if [ "$upload" -eq 0 ]; then
    echo "Next: re-run with --upload to push to App Store Connect / TestFlight, or open Xcode Organizer."
    exit 0
fi

cat > "$export_plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>destination</key>
	<string>upload</string>
	<key>method</key>
	<string>app-store-connect</string>
	<key>signingStyle</key>
	<string>automatic</string>
	<key>teamID</key>
	<string>${team_id}</string>
	<key>uploadSymbols</key>
	<true/>
</dict>
</plist>
EOF

# Pin PATH to system binaries so /usr/bin/rsync does not spawn a non-Apple rsync from Nix/Homebrew during IPA packaging.
PATH="/usr/bin:/bin:/usr/sbin:/sbin" xcodebuild \
    -exportArchive \
    -archivePath "$archive" \
    -exportOptionsPlist "$export_plist" \
    -exportPath "$export_dir" \
    -allowProvisioningUpdates \
    ${auth_args[@]+"${auth_args[@]}"} 2>&1 | tee "$build_root/upload-b${build_number}.log"

echo "Uploaded build $build_number ($bundle_id) to App Store Connect / TestFlight."
