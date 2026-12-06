"""Fail-closed bundle structure, xattr/FinderInfo, and strict codesign verifier."""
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

    check_xattrs(bundle)
    subprocess.run(
        ["codesign", "--verify", "--strict", "--verbose=2", str(bundle)],
        check=True,
        capture_output=True,
        text=True,
    )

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
