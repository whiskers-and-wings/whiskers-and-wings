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
record = {
    "name": name,
    "args": args,
    "clang": os.environ.get("CLANG_MODULE_CACHE_PATH"),
    "swift": os.environ.get("SWIFT_MODULECACHE_PATH"),
}
if name == "xcodebuild" and "-authenticationKeyPath" in args:
    kp = pathlib.Path(args[args.index("-authenticationKeyPath") + 1])
    record["auth_key_exists"] = kp.is_file()
    if kp.is_file():
        record["auth_key_mode"] = oct(kp.stat().st_mode & 0o777)
        record["auth_key_parent_mode"] = oct(kp.parent.stat().st_mode & 0o777)
        record["auth_key_header"] = kp.read_text(encoding="utf-8").splitlines()[0]
with open(os.environ["CALLS"], "a", encoding="utf-8") as stream:
    stream.write(json.dumps(record) + "\n")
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
        if os.environ.get("STUB_SKIP_BACKDROPS") != "1":
            for idx in range(1, 4):
                (app / f"backdrop-{idx:02d}.png").write_bytes(b"png")
        if os.environ.get("STUB_SKIP_CAMPAIGN_PACK") != "1":
            (app / "curated_campaign.json").write_text("{}", encoding="utf-8")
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

        self.env = {k: v for k, v in os.environ.items() if not k.startswith(("WHISKERS_", "ASC_"))}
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

    def test_build_excludes_ds_store_from_resources_art(self) -> None:
        art_dir = self.root / "Resources/Art"
        art_dir.mkdir(parents=True)
        (art_dir / "companion-rusty.png").write_bytes(b"png")
        (art_dir / ".DS_Store").write_bytes(b"junk")

        result = self.run_script("build.sh")
        self.assertEqual(result.returncode, 0, result.stderr)
        bundled_art = self.bundle / "Contents/Resources/Art"
        self.assertTrue((bundled_art / "companion-rusty.png").is_file())
        self.assertFalse((bundled_art / ".DS_Store").exists(), "build.sh must exclude .DS_Store from Resources/Art")

    def test_build_with_signing_identity_uses_hardened_runtime_and_timestamp(self) -> None:
        result = self.run_script("build.sh", WHISKERS_SIGNING_IDENTITY="Developer ID Application: Test")
        self.assertEqual(result.returncode, 0, result.stderr)
        calls = self.read_calls()
        codesign = next(c for c in calls if c["name"] == "codesign")
        self.assertEqual(
            codesign["args"],
            ["--force", "--options", "runtime", "--timestamp", "--sign", "Developer ID Application: Test", str(self.staging)],
        )
        check = calls[-1]
        self.assertEqual(check["args"], ["Tests/check_signing.py", str(self.staging)])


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

        self.env = {k: v for k, v in os.environ.items() if not k.startswith(("WHISKERS_", "ASC_"))}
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
        for script in ("build.sh", "archive-testflight.sh", "verify-ui.sh"):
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

    def test_rejects_missing_backdrop_pngs(self) -> None:
        result = self.run_archive(
            "TEAM123456",
            "com.example.whiskers",
            "5",
            STUB_SKIP_BACKDROPS="1",
        )
        self.assertEqual(result.returncode, 1)
        self.assertIn("backdrop", result.stderr)

    def test_rejects_partial_asc_api_credentials(self) -> None:
        for partial_env in (
            {"ASC_KEY_PATH": "/tmp/key.p8"},
            {"ASC_KEY_PATH": "/tmp/key.p8", "ASC_KEY_ID": "ABC123"},
            {"ASC_KEY_ID": "ABC123", "ASC_ISSUER_ID": "00000000-0000-0000-0000-000000000000"},
        ):
            with self.subTest(partial_env=partial_env):
                if self.calls.exists():
                    self.calls.unlink()
                result = self.run_archive("--upload", "TEAM123456", "com.example.whiskers", "5", **partial_env)
                self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
                self.assertIn("ASC_KEY_", result.stderr)
                self.assertEqual(self.read_calls(), [])

    def test_rejects_asc_key_path_inside_repo_root(self) -> None:
        key_in_repo = self.root / "AuthKey_TEST123.p8"
        key_in_repo.write_text("dummy", encoding="utf-8")
        result = self.run_archive(
            "--upload",
            "TEAM123456",
            "com.example.whiskers",
            "5",
            ASC_KEY_PATH=str(key_in_repo),
            ASC_KEY_ID="ABC123",
            ASC_ISSUER_ID="00000000-0000-0000-0000-000000000000",
        )
        self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
        self.assertIn("repository", result.stderr)
        self.assertEqual(self.read_calls(), [])

    def test_rejects_symlink_outside_repo_pointing_to_key_inside_repo(self) -> None:
        key_in_repo = self.root / "AuthKey_SYMLINK.p8"
        key_in_repo.write_text("dummy", encoding="utf-8")
        external_symlink = self.home / "AuthKey_SYMLINK.p8"
        external_symlink.symlink_to(key_in_repo)
        result = self.run_archive(
            "--upload",
            "TEAM123456",
            "com.example.whiskers",
            "5",
            ASC_KEY_PATH=str(external_symlink),
            ASC_KEY_ID="ABC123",
            ASC_ISSUER_ID="00000000-0000-0000-0000-000000000000",
        )
        self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
        self.assertIn("repository", result.stderr)
        self.assertEqual(self.read_calls(), [])

    def test_passes_asc_auth_args_to_both_archive_and_export(self) -> None:
        external_key = self.home / "AuthKey_TEST123.p8"
        external_key.write_text("dummy", encoding="utf-8")
        temp_script = self.root / "archive-testflight.sh"
        original_script = temp_script.read_text(encoding="utf-8")
        self.assertIn('PATH="/usr/bin:/bin:/usr/sbin:/sbin" xcodebuild', original_script)
        # Keep the stubbed xcodebuild reachable in the temp copy while asserting production keeps PATH pinned.
        temp_script.write_text(
            original_script.replace('PATH="/usr/bin:/bin:/usr/sbin:/sbin" xcodebuild', "xcodebuild"),
            encoding="utf-8",
        )
        result = self.run_archive(
            "--upload",
            "TEAM123456",
            "com.example.whiskers",
            "5",
            ASC_KEY_PATH=str(external_key),
            ASC_KEY_ID="ABC123",
            ASC_ISSUER_ID="00000000-0000-0000-0000-000000000000",
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        xcodebuild_calls = [c for c in self.read_calls() if c["name"] == "xcodebuild"]
        self.assertEqual(len(xcodebuild_calls), 2)
        for call in xcodebuild_calls:
            self.assertIn("-authenticationKeyPath", call["args"])
            self.assertIn(str(external_key), call["args"])
            self.assertIn("-authenticationKeyID", call["args"])
            self.assertIn("ABC123", call["args"])
            self.assertIn("-authenticationKeyIssuerID", call["args"])

    def _make_pass_stub(self, entries: dict[str, str], exit_code: int = 0) -> Path:
        stub_dir = self.home / "bin"
        stub_dir.mkdir(exist_ok=True)
        stub = stub_dir / "stub-pass"
        stub.write_text(
            f"#!{sys.executable}\n"
            "import json, sys\n"
            f"EXIT_CODE = {exit_code}\n"
            f"ENTRIES = {json.dumps(entries)}\n"
            "if EXIT_CODE != 0:\n"
            "    sys.exit(EXIT_CODE)\n"
            "if len(sys.argv) != 3 or sys.argv[1] != 'show':\n"
            "    sys.exit(2)\n"
            "val = ENTRIES.get(sys.argv[2])\n"
            "if val is None:\n"
            "    sys.exit(1)\n"
            "sys.stdout.write(val)\n",
            encoding="utf-8",
        )
        stub.chmod(0o700)
        return stub

    def _patch_temp_script_for_stub_xcodebuild(self) -> None:
        temp_script = self.root / "archive-testflight.sh"
        original_script = temp_script.read_text(encoding="utf-8")
        self.assertIn('PATH="/usr/bin:/bin:/usr/sbin:/sbin" xcodebuild', original_script)
        temp_script.write_text(
            original_script.replace('PATH="/usr/bin:/bin:/usr/sbin:/sbin" xcodebuild', "xcodebuild"),
            encoding="utf-8",
        )

    def test_rejects_missing_curated_campaign_json(self) -> None:
        result = self.run_archive(
            "TEAM123456",
            "com.example.whiskers",
            "5",
            STUB_SKIP_CAMPAIGN_PACK="1",
        )
        self.assertEqual(result.returncode, 1)
        self.assertIn("curated_campaign.json", result.stderr)

    def test_ephemeral_pass_key_deployed_with_strict_perms_and_cleaned_up_on_success(self) -> None:
        pass_stub = self._make_pass_stub(
            {
                "global/apple/asc-key-id": "TESTKEY123\n",
                "global/apple/asc-issuer-id": "11111111-2222-3333-4444-555555555555\n",
                "global/apple/asc-private-key": "-----BEGIN PRIVATE KEY-----\nFAKEKEYDATA\n-----END PRIVATE KEY-----\n",
            }
        )
        self._patch_temp_script_for_stub_xcodebuild()
        tmp_dir = self.home / "tmp"
        tmp_dir.mkdir()
        result = self.run_archive(
            "--upload",
            "TEAM123456",
            "com.example.whiskers",
            "5",
            ASC_PASS_PREFIX="global/apple/asc",
            ASC_PASS_BIN=str(pass_stub),
            TMPDIR=str(tmp_dir),
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        xcodebuild_calls = [c for c in self.read_calls() if c["name"] == "xcodebuild"]
        self.assertEqual(len(xcodebuild_calls), 2)
        key_paths: list[Path] = []
        for call in xcodebuild_calls:
            self.assertTrue(call.get("auth_key_exists"))
            self.assertEqual(call.get("auth_key_mode"), "0o600")
            self.assertEqual(call.get("auth_key_parent_mode"), "0o700")
            self.assertEqual(call.get("auth_key_header"), "-----BEGIN PRIVATE KEY-----")
            kp = Path(call["args"][call["args"].index("-authenticationKeyPath") + 1])
            self.assertTrue(str(kp).endswith("/AuthKey_TESTKEY123.p8"))
            self.assertNotIn(str(self.root), str(kp))
            self.assertEqual(call["args"][call["args"].index("-authenticationKeyID") + 1], "TESTKEY123")
            self.assertEqual(
                call["args"][call["args"].index("-authenticationKeyIssuerID") + 1],
                "11111111-2222-3333-4444-555555555555",
            )
            key_paths.append(kp)
        for kp in key_paths:
            self.assertFalse(kp.exists(), "Ephemeral .p8 key file must be removed after exit")
            self.assertFalse(kp.parent.exists(), "Ephemeral key temp dir must be removed after exit")

    def test_ephemeral_pass_key_cleaned_up_on_xcodebuild_failure(self) -> None:
        pass_stub = self._make_pass_stub(
            {
                "global/apple/asc-key-id": "TESTKEY123\n",
                "global/apple/asc-issuer-id": "11111111-2222-3333-4444-555555555555\n",
                "global/apple/asc-private-key": "-----BEGIN PRIVATE KEY-----\nFAKEKEYDATA\n-----END PRIVATE KEY-----\n",
            }
        )
        self._patch_temp_script_for_stub_xcodebuild()
        tmp_dir = self.home / "tmp"
        tmp_dir.mkdir()
        result = self.run_archive(
            "--upload",
            "TEAM123456",
            "com.example.whiskers",
            "5",
            ASC_PASS_PREFIX="global/apple/asc",
            ASC_PASS_BIN=str(pass_stub),
            TMPDIR=str(tmp_dir),
            XCODEBUILD_FAILURE="1",
        )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        xcodebuild_calls = [c for c in self.read_calls() if c["name"] == "xcodebuild"]
        self.assertEqual(len(xcodebuild_calls), 1)
        self.assertTrue(xcodebuild_calls[0].get("auth_key_exists"))
        kp = Path(xcodebuild_calls[0]["args"][xcodebuild_calls[0]["args"].index("-authenticationKeyPath") + 1])
        self.assertFalse(kp.exists(), "Ephemeral .p8 key file must be removed after failure")
        self.assertFalse(kp.parent.exists(), "Ephemeral key temp dir must be removed after failure")

    def test_rejects_mixing_asc_pass_prefix_with_static_asc_vars(self) -> None:
        for extra in (
            {"ASC_KEY_PATH": "/tmp/key.p8"},
            {"ASC_KEY_ID": "ABC123"},
            {"ASC_ISSUER_ID": "11111111-2222-3333-4444-555555555555"},
        ):
            with self.subTest(extra=extra):
                if self.calls.exists():
                    self.calls.unlink()
                result = self.run_archive(
                    "--upload",
                    "TEAM123456",
                    "com.example.whiskers",
                    "5",
                    ASC_PASS_PREFIX="global/apple/asc",
                    **extra,
                )
                self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
                self.assertEqual(self.read_calls(), [])

    def test_rejects_asc_pass_bin_without_asc_pass_prefix(self) -> None:
        result = self.run_archive(
            "--upload",
            "TEAM123456",
            "com.example.whiskers",
            "5",
            ASC_PASS_BIN="/bin/true",
        )
        self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
        self.assertIn("ASC_PASS_PREFIX", result.stderr)
        self.assertEqual(self.read_calls(), [])

    def test_rejects_invalid_pass_prefix_or_malformed_pass_secrets_and_cleans_up(self) -> None:
        tmp_dir = self.home / "tmp"
        tmp_dir.mkdir()

        with self.subTest(case="traversal-prefix"):
            if self.calls.exists():
                self.calls.unlink()
            result = self.run_archive(
                "--upload",
                "TEAM123456",
                "com.example.whiskers",
                "5",
                ASC_PASS_PREFIX="../escape",
                TMPDIR=str(tmp_dir),
            )
            self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
            self.assertEqual(self.read_calls(), [])

        with self.subTest(case="invalid-pem-header"):
            if self.calls.exists():
                self.calls.unlink()
            pass_stub = self._make_pass_stub(
                {
                    "global/apple/asc-key-id": "TESTKEY123\n",
                    "global/apple/asc-issuer-id": "11111111-2222-3333-4444-555555555555\n",
                    "global/apple/asc-private-key": "NOT-A-PEM-KEY\n",
                }
            )
            result = self.run_archive(
                "--upload",
                "TEAM123456",
                "com.example.whiskers",
                "5",
                ASC_PASS_PREFIX="global/apple/asc",
                ASC_PASS_BIN=str(pass_stub),
                TMPDIR=str(tmp_dir),
            )
            self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
            self.assertEqual([c for c in self.read_calls() if c["name"] == "xcodebuild"], [])
            self.assertEqual(list(tmp_dir.glob("whiskers-asc.*")), [])

        with self.subTest(case="slash-in-key-id"):
            if self.calls.exists():
                self.calls.unlink()
            pass_stub = self._make_pass_stub(
                {
                    "global/apple/asc-key-id": "BAD/ID\n",
                    "global/apple/asc-issuer-id": "11111111-2222-3333-4444-555555555555\n",
                    "global/apple/asc-private-key": "-----BEGIN PRIVATE KEY-----\nFAKEKEYDATA\n-----END PRIVATE KEY-----\n",
                }
            )
            result = self.run_archive(
                "--upload",
                "TEAM123456",
                "com.example.whiskers",
                "5",
                ASC_PASS_PREFIX="global/apple/asc",
                ASC_PASS_BIN=str(pass_stub),
                TMPDIR=str(tmp_dir),
            )
            self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
            self.assertEqual([c for c in self.read_calls() if c["name"] == "xcodebuild"], [])

        with self.subTest(case="tmpdir-inside-repo"):
            if self.calls.exists():
                self.calls.unlink()
            pass_stub = self._make_pass_stub(
                {
                    "global/apple/asc-key-id": "TESTKEY123\n",
                    "global/apple/asc-issuer-id": "11111111-2222-3333-4444-555555555555\n",
                    "global/apple/asc-private-key": "-----BEGIN PRIVATE KEY-----\nFAKEKEYDATA\n-----END PRIVATE KEY-----\n",
                }
            )
            result = self.run_archive(
                "--upload",
                "TEAM123456",
                "com.example.whiskers",
                "5",
                ASC_PASS_PREFIX="global/apple/asc",
                ASC_PASS_BIN=str(pass_stub),
                TMPDIR=str(self.root),
            )
            self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
            self.assertEqual([c for c in self.read_calls() if c["name"] == "xcodebuild"], [])
            self.assertEqual(list(self.root.glob("whiskers-asc.*")), [])


if __name__ == "__main__":
    unittest.main()
