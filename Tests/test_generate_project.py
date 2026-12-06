"""Verify declarative Xcode project generation is deterministic and complete."""
from pathlib import Path
import shutil
import tempfile
import unittest

import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import generate_project  # noqa: E402


class GenerateProjectTests(unittest.TestCase):
    def test_generates_deterministic_pbxproj_with_all_sources(self) -> None:
        with tempfile.TemporaryDirectory(prefix="whiskers-xcodeproj-") as tmp:
            temp_root = Path(tmp)
            shutil.copytree(ROOT / "Sources", temp_root / "Sources")
            shutil.copy(ROOT / "PrivacyInfo.xcprivacy", temp_root / "PrivacyInfo.xcprivacy")
            shutil.copy(ROOT / "iOS-Info.plist", temp_root / "iOS-Info.plist")

            first = generate_project.generate_project(temp_root).read_text(encoding="utf-8")
            second = generate_project.generate_project(temp_root).read_text(encoding="utf-8")

            self.assertEqual(first, second, "generate_project.py output must be deterministic")
            self.assertIn("Sources/WhiskersCore/DeterministicRNG.swift", first)
            self.assertIn("Sources/WhiskersAndWings/WhiskersAndWingsApp.swift", first)
            self.assertIn("Sources/WhiskersAndWings/ContentView.swift", first)
            self.assertIn("PrivacyInfo.xcprivacy", first)
            self.assertIn('IPHONEOS_DEPLOYMENT_TARGET = "17.0"', first)
            self.assertIn('WHISKERS_APP_BUNDLE_IDENTIFIER = "local.whiskersandwings.app"', first)
            self.assertIn('SWIFT_INCLUDE_PATHS = "\\"$(SRCROOT)/Sources/WhiskersAudioDSP/include\\""', first)


if __name__ == "__main__":
    unittest.main()
