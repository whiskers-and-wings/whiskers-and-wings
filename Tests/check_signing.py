"""Fail-closed bundle structure, xattr/FinderInfo, and strict codesign verifier."""
from __future__ import annotations

import argparse
from pathlib import Path
import plistlib
import subprocess


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def check_xattrs(bundle: Path) -> None:
    result = subprocess.run(
        ["xattr", "-r", str(bundle)],
        check=True,
        capture_output=True,
        text=True,
    )
    forbidden = [
        line.strip()
        for line in result.stdout.splitlines()
        if "com.apple.FinderInfo" in line or "com.apple.ResourceFork" in line
    ]
    require(
        not forbidden,
        "Disallowed extended attributes present on bundle: " + ", ".join(forbidden),
    )


def check_no_ds_store(bundle: Path) -> None:
    found = sorted(str(p.relative_to(bundle)) for p in bundle.rglob(".DS_Store"))
    require(
        not found,
        "Disallowed .DS_Store files present in bundle: " + ", ".join(found),
    )


def check_signature_details(bundle: Path, *, is_mac: bool) -> None:
    detail = subprocess.run(
        ["codesign", "-dv", "--verbose=4", str(bundle)],
        check=True,
        capture_output=True,
        text=True,
    )
    combined = "\n".join(part for part in (detail.stdout, detail.stderr) if part)
    signature_value: str | None = None
    team_identifier: str | None = None
    timestamp_value: str | None = None
    authorities: list[str] = []
    has_runtime = False

    for raw_line in combined.splitlines():
        line = raw_line.strip()
        if line.startswith("Signature="):
            signature_value = line.split("=", 1)[1].strip()
        elif line.startswith("TeamIdentifier="):
            team_identifier = line.split("=", 1)[1].strip()
        elif line.startswith("Timestamp="):
            timestamp_value = line.split("=", 1)[1].strip()
        elif line.startswith("Authority="):
            authorities.append(line.split("=", 1)[1].strip())
        elif line.startswith("CodeDirectory ") and "(runtime)" in line:
            has_runtime = True

    require(
        signature_value is None or signature_value.lower() != "adhoc",
        "Ad-hoc signature (Signature=adhoc) rejected in non-basic signing verification",
    )
    require(
        bool(team_identifier) and team_identifier.lower() != "not set",
        "Bundle signature missing a valid TeamIdentifier",
    )
    if is_mac:
        require(
            any(a.startswith("Developer ID Application:") for a in authorities),
            "macOS release signature must use a Developer ID Application certificate",
        )
        require(
            has_runtime,
            "macOS release signature missing Hardened Runtime flag (runtime)",
        )
        require(
            bool(timestamp_value) and timestamp_value.lower() != "none",
            "macOS release signature missing secure Timestamp=",
        )


def check_bundle(bundle: Path, *, basic: bool) -> str:
    bundle = Path(bundle)
    require(bundle.is_dir(), f"Bundle directory not found: {bundle}")

    is_mac = (bundle / "Contents/Info.plist").is_file()
    content = bundle / "Contents" if is_mac else bundle
    info_path = content / "Info.plist"
    require(info_path.is_file(), f"Missing Info.plist in {bundle}")

    info = plistlib.loads(info_path.read_bytes())
    bundle_id = info.get("CFBundleIdentifier")
    executable = info.get("CFBundleExecutable")
    require(bool(bundle_id), "Info.plist missing CFBundleIdentifier")
    require(bool(executable), "Info.plist missing CFBundleExecutable")

    exec_path = (content / "MacOS" / executable) if is_mac else (content / executable)
    require(exec_path.is_file(), f"Missing executable: {exec_path}")

    if not is_mac and not basic:
        require(
            info.get("CFBundleSupportedPlatforms") == ["iPhoneOS"],
            "Expected a physical iOS build, not Simulator",
        )
        require(
            (bundle / "embedded.mobileprovision").is_file(),
            "Missing embedded.mobileprovision in physical iOS bundle",
        )

    check_no_ds_store(bundle)
    check_xattrs(bundle)
    subprocess.run(
        ["codesign", "--verify", "--strict", "--verbose=2", str(bundle)],
        check=True,
        capture_output=True,
        text=True,
    )
    if not basic:
        check_signature_details(bundle, is_mac=is_mac)

    mode = "Basic ad-hoc signing" if basic else "Signed bundle"
    platform = "macOS" if is_mac else "iOS"
    return f"PASS: {mode} ({platform}, {bundle_id}) strict verification passed."


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bundle", type=Path, help="Path to .app bundle")
    parser.add_argument(
        "--basic",
        action="store_true",
        help="Verify basic local/ad-hoc signed bundle",
    )
    args = parser.parse_args()
    try:
        print(check_bundle(args.bundle, basic=args.basic))
    except (
        ValueError,
        OSError,
        subprocess.CalledProcessError,
        plistlib.InvalidFileException,
        KeyError,
    ) as error:
        details = ""
        if isinstance(error, subprocess.CalledProcessError) and error.stderr:
            details = f" ({error.stderr.strip()})"
        parser.exit(1, f"FAIL: {error}{details}\n")


if __name__ == "__main__":
    main()
