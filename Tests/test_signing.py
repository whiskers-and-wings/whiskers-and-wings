"""Verify fail-closed signing and extended-attribute checks."""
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

    def test_passes_clean_mac_bundle_when_codesign_passes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            bundle = self.make_mac_bundle(Path(tmp))
            ok_xattr = subprocess.CompletedProcess(["xattr"], 0, stdout="", stderr="")
            ok_sign = subprocess.CompletedProcess(["codesign"], 0, stdout="", stderr="")
            with patch("subprocess.run", side_effect=[ok_xattr, ok_sign]):
                message = check_signing.check_bundle(bundle, basic=True)
            self.assertIn("PASS:", message)
            self.assertIn("local.whiskersandwings.app", message)


if __name__ == "__main__":
    unittest.main()
