"""Verify fail-closed signing and extended-attribute checks."""
from __future__ import annotations

from pathlib import Path
import plistlib
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import sys

TESTS_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(TESTS_DIR))
import check_signing  # noqa: E402


class SigningCheckerTests(unittest.TestCase):
    def make_mac_bundle(self, root: Path) -> Path:
        bundle = root / "WhiskersAndWings.app"
        (bundle / "Contents/MacOS").mkdir(parents=True)
        (bundle / "Contents/MacOS/WhiskersAndWings").write_bytes(b"binary")
        info = {
            "CFBundleIdentifier": "local.whiskersandwings.app",
            "CFBundleExecutable": "WhiskersAndWings",
        }
        (bundle / "Contents/Info.plist").write_bytes(plistlib.dumps(info))
        return bundle

    def make_ios_bundle(
        self,
        root: Path,
        *,
        include_provision: bool = True,
        platforms: list[str] | None = None,
    ) -> Path:
        bundle = root / "WhiskersAndWings.app"
        bundle.mkdir(parents=True)
        (bundle / "WhiskersAndWings").write_bytes(b"binary")
        info = {
            "CFBundleIdentifier": "com.example.whiskersandwings",
            "CFBundleExecutable": "WhiskersAndWings",
            "CFBundleSupportedPlatforms": platforms if platforms is not None else ["iPhoneOS"],
        }
        (bundle / "Info.plist").write_bytes(plistlib.dumps(info))
        if include_provision:
            (bundle / "embedded.mobileprovision").write_bytes(b"profile")
        return bundle

    def test_rejects_missing_info_plist(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            bundle = Path(tmp) / "Empty.app"
            bundle.mkdir()
            with self.assertRaises(ValueError):
                check_signing.check_bundle(bundle, basic=True)

    def test_rejects_finder_info_xattr(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            bundle = self.make_mac_bundle(Path(tmp))
            fake_xattr = subprocess.CompletedProcess(
                ["xattr", "-r", str(bundle)],
                0,
                stdout=f"{bundle}: com.apple.FinderInfo\n",
                stderr="",
            )
            with patch("subprocess.run", return_value=fake_xattr):
                with self.assertRaisesRegex(ValueError, "FinderInfo"):
                    check_signing.check_bundle(bundle, basic=True)

    def test_passes_clean_mac_bundle_when_codesign_passes_basic(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            bundle = self.make_mac_bundle(Path(tmp))
            ok_xattr = subprocess.CompletedProcess(["xattr"], 0, stdout="", stderr="")
            ok_sign = subprocess.CompletedProcess(["codesign"], 0, stdout="", stderr="")
            with patch("subprocess.run", side_effect=[ok_xattr, ok_sign]):
                message = check_signing.check_bundle(bundle, basic=True)
            self.assertIn("PASS:", message)
            self.assertIn("Basic ad-hoc signing", message)
            self.assertIn("local.whiskersandwings.app", message)

    def test_non_basic_rejects_adhoc_signature(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            bundle = self.make_mac_bundle(Path(tmp))
            ok_xattr = subprocess.CompletedProcess(["xattr"], 0, stdout="", stderr="")
            ok_verify = subprocess.CompletedProcess(["codesign"], 0, stdout="", stderr="")
            adhoc_detail = subprocess.CompletedProcess(
                ["codesign", "-dv", "--verbose=4", str(bundle)],
                0,
                stdout="",
                stderr="Identifier=local.whiskersandwings.app\nSignature=adhoc\nTeamIdentifier=not set\n",
            )
            with patch("subprocess.run", side_effect=[ok_xattr, ok_verify, adhoc_detail]):
                with self.assertRaisesRegex(ValueError, "Ad-hoc"):
                    check_signing.check_bundle(bundle, basic=False)

    def test_non_basic_rejects_unset_or_missing_team_identifier(self) -> None:
        for stderr in (
            "Identifier=local.whiskersandwings.app\nAuthority=Apple Development\nTeamIdentifier=not set\n",
            "Identifier=local.whiskersandwings.app\nAuthority=Apple Development\n",
            "Identifier=local.whiskersandwings.app\nTeamIdentifier=\n",
        ):
            with self.subTest(stderr=stderr):
                with tempfile.TemporaryDirectory() as tmp:
                    bundle = self.make_mac_bundle(Path(tmp))
                    ok_xattr = subprocess.CompletedProcess(["xattr"], 0, stdout="", stderr="")
                    ok_verify = subprocess.CompletedProcess(["codesign"], 0, stdout="", stderr="")
                    detail = subprocess.CompletedProcess(
                        ["codesign", "-dv", "--verbose=4", str(bundle)],
                        0,
                        stdout="",
                        stderr=stderr,
                    )
                    with patch("subprocess.run", side_effect=[ok_xattr, ok_verify, detail]):
                        with self.assertRaisesRegex(ValueError, "TeamIdentifier"):
                            check_signing.check_bundle(bundle, basic=False)

    def test_rejects_ds_store_inside_bundle(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            bundle = self.make_mac_bundle(Path(tmp))
            (bundle / "Contents/Resources").mkdir(parents=True)
            (bundle / "Contents/Resources/.DS_Store").write_bytes(b"junk")
            with self.assertRaisesRegex(ValueError, r"\.DS_Store"):
                check_signing.check_bundle(bundle, basic=True)

    def test_non_basic_passes_mac_bundle_with_valid_team_identifier(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            bundle = self.make_mac_bundle(Path(tmp))
            ok_xattr = subprocess.CompletedProcess(["xattr"], 0, stdout="", stderr="")
            ok_verify = subprocess.CompletedProcess(["codesign"], 0, stdout="", stderr="")
            signed_detail = subprocess.CompletedProcess(
                ["codesign", "-dv", "--verbose=4", str(bundle)],
                0,
                stdout="",
                stderr=(
                    "Identifier=local.whiskersandwings.app\n"
                    "CodeDirectory v=20500 size=512 flags=0x10000(runtime) hashes=10+3 location=embedded\n"
                    "Authority=Developer ID Application: Example (TEAM123456)\n"
                    "Timestamp=Dec 28, 2026 at 9:00:00 PM\n"
                    "TeamIdentifier=TEAM123456\n"
                ),
            )
            with patch("subprocess.run", side_effect=[ok_xattr, ok_verify, signed_detail]):
                message = check_signing.check_bundle(bundle, basic=False)
            self.assertIn("PASS: Signed bundle (macOS,", message)

    def test_non_basic_mac_rejects_missing_hardened_runtime_or_timestamp(self) -> None:
        cases = (
            (
                "runtime",
                "Identifier=local.whiskersandwings.app\n"
                "CodeDirectory v=20400 size=512 flags=0x0(none) hashes=10+3 location=embedded\n"
                "Authority=Developer ID Application: Example (TEAM123456)\n"
                "Timestamp=Dec 28, 2026 at 9:00:00 PM\n"
                "TeamIdentifier=TEAM123456\n",
            ),
            (
                "Timestamp",
                "Identifier=local.whiskersandwings.app\n"
                "CodeDirectory v=20500 size=512 flags=0x10000(runtime) hashes=10+3 location=embedded\n"
                "Authority=Developer ID Application: Example (TEAM123456)\n"
                "TeamIdentifier=TEAM123456\n",
            ),
            (
                "Developer ID Application",
                "Identifier=local.whiskersandwings.app\n"
                "CodeDirectory v=20500 size=512 flags=0x10000(runtime) hashes=10+3 location=embedded\n"
                "Authority=Apple Development: Example (TEAM123456)\n"
                "Timestamp=Dec 28, 2026 at 9:00:00 PM\n"
                "TeamIdentifier=TEAM123456\n",
            ),
        )
        for expected_regex, stderr in cases:
            with self.subTest(expected=expected_regex):
                with tempfile.TemporaryDirectory() as tmp:
                    bundle = self.make_mac_bundle(Path(tmp))
                    ok_xattr = subprocess.CompletedProcess(["xattr"], 0, stdout="", stderr="")
                    ok_verify = subprocess.CompletedProcess(["codesign"], 0, stdout="", stderr="")
                    detail = subprocess.CompletedProcess(
                        ["codesign", "-dv", "--verbose=4", str(bundle)],
                        0,
                        stdout="",
                        stderr=stderr,
                    )
                    with patch("subprocess.run", side_effect=[ok_xattr, ok_verify, detail]):
                        with self.assertRaisesRegex(ValueError, expected_regex):
                            check_signing.check_bundle(bundle, basic=False)

    def test_non_basic_ios_requires_embedded_mobileprovision(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            bundle = self.make_ios_bundle(Path(tmp), include_provision=False)
            with self.assertRaisesRegex(ValueError, "embedded.mobileprovision"):
                check_signing.check_bundle(bundle, basic=False)

    def test_non_basic_ios_passes_with_provision_and_team_identifier(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            bundle = self.make_ios_bundle(Path(tmp), include_provision=True)
            ok_xattr = subprocess.CompletedProcess(["xattr"], 0, stdout="", stderr="")
            ok_verify = subprocess.CompletedProcess(["codesign"], 0, stdout="", stderr="")
            signed_detail = subprocess.CompletedProcess(
                ["codesign", "-dv", "--verbose=4", str(bundle)],
                0,
                stdout="",
                stderr=(
                    "Identifier=com.example.whiskersandwings\n"
                    "Authority=Apple Distribution: Example (TEAM123456)\n"
                    "TeamIdentifier=TEAM123456\n"
                ),
            )
            with patch("subprocess.run", side_effect=[ok_xattr, ok_verify, signed_detail]):
                message = check_signing.check_bundle(bundle, basic=False)
            self.assertIn("PASS: Signed bundle (iOS, com.example.whiskersandwings)", message)


if __name__ == "__main__":
    unittest.main()
