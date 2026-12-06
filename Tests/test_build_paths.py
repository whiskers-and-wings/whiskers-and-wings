"""Exercise build.sh, test.sh, and archive-testflight.sh in an isolated HOME with spaces in paths."""
from __future__ import annotations

import json
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]

STUB_TOOL = r'''
import json, os, pathlib, plistlib, sys
name = pathlib.Path(sys.argv[0]).name
args = sys.argv[1:]
with open(os.environ["CALLS"], "a", encoding="utf-8") as stream:
    stream.write(json.dumps({
        "name": name,
        "args": args,
        "clang": os.environ.get("CLANG_MODULE_CACHE_PATH"),
        "swift": os.environ.get("SWIFT_MODULECACHE_PATH"),
    }) + "\n")
if name == "swift" and args and args[0] == "build":
    scratch = pathlib.Path(args[args.index("--scratch-path") + 1])
    release = scratch / "arm64-apple-macosx/release"
    release.mkdir(parents=True, exist_ok=True)
    if not (scratch / "release").exists():
        (scratch / "release").symlink_to("arm64-apple-macosx/release")
    (release / "WhiskersAndWings").write_bytes(b"fixture executable")
if name == "codesign":
    sys.exit(int(os.environ.get("SIGN_FAILURE", "0")))
if name == "python3":
    sys.exit(int(os.environ.get("CHECK_FAILURE", "0")))
if name == "xcodebuild":
    if "-archivePath" in args:
        archive = pathlib.Path(args[args.index("-archivePath") + 1])
        app = archive / "Products/Applications/WhiskersAndWings.app"
        app.mkdir(parents=True, exist_ok=True)
        (app / "WhiskersAndWings").write_bytes(b"ios binary")
        (app / "PrivacyInfo.xcprivacy").write_text("<plist/>", encoding="utf-8")
        (app / "embedded.mobileprovision").write_bytes(b"profile")
        for idx in range(1, 19):
            (app / f"companion-{idx:02d}.png").write_bytes(b"png")
        bundle_id = os.environ.get("STUB_ARCHIVED_BUNDLE_ID")
        build_num = os.environ.get("STUB_ARCHIVED_BUILD_NUMBER")
        if bundle_id is None:
            for item in args:
                if item.startswith("WHISKERS_APP_BUNDLE_IDENTIFIER="):
                    bundle_id = item.split("=", 1)[1]
        if build_num is None:
            for item in args:
                if item.startswith("CURRENT_PROJECT_VERSION="):
                    build_num = item.split("=", 1)[1]
        info = {
            "CFBundleIdentifier": bundle_id or "com.example.whiskers",
            "CFBundleExecutable": "WhiskersAndWings",
            "CFBundleVersion": build_num or "1",
            "CFBundleShortVersionString": "0.3.0",
            "CFBundleSupportedPlatforms": ["iPhoneOS"],
        }
        (app / "Info.plist").write_bytes(plistlib.dumps(info))
    sys.exit(int(os.environ.get("XCODEBUILD_FAILURE", "0")))
'''


class BuildPathTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory(prefix="whiskers paths ")
        self.addCleanup(self.temporary.cleanup)
        base = Path(self.temporary.name).resolve()
        self.root = base / "Source Space"
        self.home = base / "Home Space"
        self.root.mkdir()
        self.home.mkdir()
        for name in ("build.sh", "test.sh", "macOS-Info.plist", "PrivacyInfo.xcprivacy"):
            shutil.copy(ROOT / name, self.root / name)
        (self.root / "Tests").mkdir()
        shutil.copy(ROOT / "Tests/check_signing.py", self.root / "Tests/check_signing.py")

        self.external = self.home / "Library/Developer/Projects/WhiskersAndWings"
        self.bundle = self.external / "Build/Products/Release/WhiskersAndWings.app"
        self.staging = Path(str(self.bundle) + ".staging")
        self.binary = self.bundle / "Contents/MacOS/WhiskersAndWings"
        self.calls = base / "calls.jsonl"

        bin_dir = base / "bin"
        bin_dir.mkdir()
        for name in ("swift", "codesign", "xattr", "python3"):
            stub = bin_dir / name
            stub.write_text(f"#!{sys.executable}\n" + STUB_TOOL, encoding="utf-8")
            stub.chmod(0o700)

        self.env = {k: v for k, v in os.environ.items() if not k.startswith("WHISKERS_")}
        self.env.update(
            HOME=str(self.home),
            PATH=str(bin_dir) + ":" + os.environ["PATH"],
            CALLS=str(self.calls),
        )

    def run_script(self, name: str, **extra_env: str) -> subprocess.CompletedProcess:
        return subprocess.run(
            ["/bin/bash", str(self.root / name)],
            env=dict(self.env, **extra_env),
            capture_output=True,
            text=True,
        )

    def read_calls(self) -> list[dict]:
        if not self.calls.is_file():
            return []
        return [
            json.loads(line)
            for line in self.calls.read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]

    def test_build_uses_external_products_intermediates_caches_and_staging(self) -> None:
        result = self.run_script("build.sh")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(self.binary.is_file(), "Mac bundle must be built outside workspace")
        self.assertEqual(self.binary.read_bytes(), b"fixture executable")
        self.assertTrue((self.bundle / "Contents/Info.plist").is_file())
        self.assertTrue((self.bundle / "Contents/Resources/PrivacyInfo.xcprivacy").is_file())
        self.assertFalse(self.staging.exists(), "Staging directory must be moved/cleaned after swap")

        for forbidden in (".build", ".cache", ".test-build", "build"):
            self.assertFalse(
                (self.root / forbidden).exists(),
                f"build.sh unexpectedly created {forbidden} inside source workspace",
            )

        calls = self.read_calls()
        swift = next(c for c in calls if c["name"] == "swift")
        self.assertEqual(
            swift["args"][swift["args"].index("--scratch-path") + 1],
            str(self.external / "Build/Intermediates.noindex"),
        )
        self.assertEqual(
            swift["args"][swift["args"].index("--cache-path") + 1],
            str(self.external / "Cache/swiftpm"),
        )
        self.assertEqual(swift["clang"], str(self.external / "Cache/clang"))
        self.assertEqual(swift["swift"], swift["clang"])
        self.assertEqual([c["name"] for c in calls], ["swift", "xattr", "codesign", "python3"])
        self.assertEqual(calls[1]["args"], ["-cr", str(self.staging)])
        self.assertEqual(calls[2]["args"], ["--force", "--sign", "-", str(self.staging)])
        self.assertEqual(calls[-1]["args"], ["Tests/check_signing.py", str(self.staging), "--basic"])
        self.assertIn(str(self.bundle), result.stdout)

    def test_signing_or_verification_failure_fails_closed_and_preserves_prior_bundle(self) -> None:
        for setting in ("SIGN_FAILURE", "CHECK_FAILURE"):
            with self.subTest(setting=setting):
                (self.bundle / "Contents/MacOS").mkdir(parents=True, exist_ok=True)
                self.binary.write_bytes(b"prior verified candidate")

                result = self.run_script("build.sh", **{setting: "7"})
                self.assertEqual(result.returncode, 7, result.stderr)
                self.assertNotIn("Built:", result.stdout)
                self.assertTrue(self.binary.is_file(), "Prior verified bundle must survive failed build")
                self.assertEqual(self.binary.read_bytes(), b"prior verified candidate")
                self.assertFalse(self.staging.exists(), "Staging bundle must be cleaned up on failure")

    def test_test_script_uses_external_scratch_and_caches(self) -> None:
        result = self.run_script("test.sh")
        self.assertEqual(result.returncode, 0, result.stderr)
        for forbidden in (".build", ".cache", ".test-build", "build"):
            self.assertFalse(
                (self.root / forbidden).exists(),
                f"test.sh unexpectedly created {forbidden} inside source workspace",
            )
        calls = self.read_calls()
        swift = next(c for c in calls if c["name"] == "swift")
        self.assertEqual(swift["args"][0], "test")
        self.assertEqual(
            swift["args"][swift["args"].index("--scratch-path") + 1],
            str(self.external / "Build/TestIntermediates.noindex"),
        )
        self.assertEqual(
            swift["args"][swift["args"].index("--cache-path") + 1],
            str(self.external / "Cache/swiftpm"),
        )


class ArchiveTestFlightTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory(prefix="whiskers archive ")
        self.addCleanup(self.temporary.cleanup)
        base = Path(self.temporary.name).resolve()
        self.root = base / "Source Space"
        self.home = base / "Home Space"
        self.root.mkdir()
        self.home.mkdir()
        for name in ("archive-testflight.sh", "generate_project.py", "iOS-Info.plist", "PrivacyInfo.xcprivacy"):
            shutil.copy(ROOT / name, self.root / name)
        (self.root / "Tests").mkdir()
        shutil.copy(ROOT / "Tests/check_signing.py", self.root / "Tests/check_signing.py")

        self.calls = base / "calls.jsonl"
        bin_dir = base / "bin"
        bin_dir.mkdir()
        for name in ("xcodebuild", "python3"):
            stub = bin_dir / name
            stub.write_text(f"#!{sys.executable}\n" + STUB_TOOL, encoding="utf-8")
            stub.chmod(0o700)

        self.env = {k: v for k, v in os.environ.items() if not k.startswith("WHISKERS_")}
        self.env.update(
            HOME=str(self.home),
            PATH=str(bin_dir) + ":" + os.environ["PATH"],
            CALLS=str(self.calls),
        )

    def run_archive(self, *args: str, **extra_env: str) -> subprocess.CompletedProcess:
        return subprocess.run(
            ["/bin/bash", str(self.root / "archive-testflight.sh"), *args],
            env=dict(self.env, **extra_env),
            capture_output=True,
            text=True,
        )

    def read_calls(self) -> list[dict]:
        if not self.calls.is_file():
            return []
        return [
            json.loads(line)
            for line in self.calls.read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]

    def test_shell_scripts_pass_apple_bash_syntax_check(self) -> None:
        for script in ("build.sh", "archive-testflight.sh"):
            with self.subTest(script=script):
                result = subprocess.run(
                    ["/bin/bash", "-n", str(ROOT / script)],
                    capture_output=True,
                    text=True,
                )
                self.assertEqual(result.returncode, 0, result.stderr)

    def test_rejects_invalid_build_numbers_before_running_xcodebuild(self) -> None:
        for bad in ("", "abc", "1.2.3.4", "1a", "-1", "1..2", ".1", "1."):
            with self.subTest(build_number=bad):
                if self.calls.exists():
                    self.calls.unlink()
                result = self.run_archive("TEAM123456", "com.example.whiskers", bad)
                self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
                self.assertIn("Invalid BUILD_NUMBER", result.stderr)
                self.assertEqual(self.read_calls(), [])

    def test_accepts_valid_build_numbers_and_verifies_archived_plist(self) -> None:
        for good in ("1", "2.4", "1.2.3"):
            with self.subTest(build_number=good):
                if self.calls.exists():
                    self.calls.unlink()
                result = self.run_archive("TEAM123456", "com.example.whiskers", good)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertIn(f"WhiskersAndWings-b{good}.xcarchive", result.stdout)
                calls = self.read_calls()
                self.assertEqual([c["name"] for c in calls], ["python3", "xcodebuild", "python3"])

    def test_rejects_mismatched_archived_bundle_id_or_build_number(self) -> None:
        mismatch_id = self.run_archive(
            "TEAM123456",
            "com.example.whiskers",
            "5",
            STUB_ARCHIVED_BUNDLE_ID="com.other.app",
        )
        self.assertEqual(mismatch_id.returncode, 1)
        self.assertIn("CFBundleIdentifier", mismatch_id.stderr)

        mismatch_ver = self.run_archive(
            "TEAM123456",
            "com.example.whiskers",
            "5",
            STUB_ARCHIVED_BUILD_NUMBER="99",
        )
        self.assertEqual(mismatch_ver.returncode, 1)
        self.assertIn("CFBundleVersion", mismatch_ver.stderr)


if __name__ == "__main__":
    unittest.main()
