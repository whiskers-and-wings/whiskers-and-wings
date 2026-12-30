"""Verify declarative Xcode project generation is deterministic and stock-Python compatible."""
from __future__ import annotations

from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as ET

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
            self.assertIn("Sources/WhiskersCore/Resources/curated_campaign.json", first)
            self.assertIn("PrivacyInfo.xcprivacy", first)
            self.assertIn('IPHONEOS_DEPLOYMENT_TARGET = "17.0"', first)
            self.assertIn('WHISKERS_APP_BUNDLE_IDENTIFIER = "local.whiskersandwings.app"', first)
            self.assertIn('SWIFT_INCLUDE_PATHS = "\\"$(SRCROOT)/Sources/WhiskersAudioDSP/include\\""', first)
            self.assertIn('productType = "com.apple.product-type.library.static"', first)
            self.assertIn('name = WhiskersCore;', first)
            self.assertIn('SKIP_INSTALL = "YES"', first)
            self.assertIn('PRODUCT_MODULE_NAME = "WhiskersCore"', first)
            self.assertIn("libWhiskersCore.a", first)
            self.assertIn("PBXTargetDependency", first)
            self.assertIn("PBXContainerItemProxy", first)
            self.assertNotIn("DEVELOPMENT_TEAM", first)

            configured = generate_project.generate_project(
                temp_root,
                team_id="TEAM123456",
                bundle_id="com.example.whiskers",
                build_number="7",
            ).read_text(encoding="utf-8")
            self.assertIn('DEVELOPMENT_TEAM = "TEAM123456"', configured)
            self.assertIn('WHISKERS_APP_BUNDLE_IDENTIFIER = "com.example.whiskers"', configured)
            self.assertIn('CURRENT_PROJECT_VERSION = "7"', configured)

    def test_generates_ui_test_target_and_shared_scheme_when_present(self) -> None:
        with tempfile.TemporaryDirectory(prefix="whiskers-uitestproj-") as tmp:
            temp_root = Path(tmp)
            shutil.copytree(ROOT / "Sources", temp_root / "Sources")
            shutil.copy(ROOT / "PrivacyInfo.xcprivacy", temp_root / "PrivacyInfo.xcprivacy")
            shutil.copy(ROOT / "iOS-Info.plist", temp_root / "iOS-Info.plist")
            ui_dir = temp_root / "Tests/WhiskersUITests"
            ui_dir.mkdir(parents=True)
            (ui_dir / "SmokeUITests.swift").write_text("import XCTest\nfinal class SmokeUITests: XCTestCase {}\n", encoding="utf-8")

            pbx1 = generate_project.generate_project(temp_root).read_text(encoding="utf-8")
            scheme1 = (temp_root / "WhiskersAndWings.xcodeproj/xcshareddata/xcschemes/WhiskersAndWings.xcscheme").read_text(encoding="utf-8")
            pbx2 = generate_project.generate_project(temp_root).read_text(encoding="utf-8")
            scheme2 = (temp_root / "WhiskersAndWings.xcodeproj/xcshareddata/xcschemes/WhiskersAndWings.xcscheme").read_text(encoding="utf-8")

            self.assertEqual(pbx1, pbx2)
            self.assertEqual(scheme1, scheme2)
            self.assertIn("WhiskersAndWingsUITests", pbx1)
            self.assertIn('productType = "com.apple.product-type.bundle.ui-testing"', pbx1)
            self.assertIn('USES_XCTRUNNER = "YES"', pbx1)
            self.assertIn('buildForTesting = "YES"', scheme1)
            self.assertIn('buildForArchiving = "NO"', scheme1)
            self.assertIn("WhiskersAndWingsUITests.xctest", scheme1)
            scheme_root = ET.fromstring(scheme1)
            test_action = scheme_root.find("TestAction")
            launch_action = scheme_root.find("LaunchAction")
            self.assertIsNotNone(test_action)
            self.assertIsNotNone(launch_action)
            self.assertEqual(test_action.attrib.get("disableMainThreadChecker"), "NO")
            self.assertEqual(launch_action.attrib.get("disableMainThreadChecker"), "NO")

    def test_ignores_stray_sources_outside_known_modules(self) -> None:
        with tempfile.TemporaryDirectory(prefix="whiskers-stray-") as tmp:
            temp_root = Path(tmp)
            shutil.copytree(ROOT / "Sources", temp_root / "Sources")
            (temp_root / "Sources/Tools").mkdir(parents=True)
            (temp_root / "Sources/Tools/Scratch.swift").write_text("let unused = 1\n", encoding="utf-8")
            pbxproj = generate_project.generate_project(temp_root).read_text(encoding="utf-8")
            self.assertNotIn("Scratch.swift", pbxproj)
            self.assertNotIn("Sources/Tools", pbxproj)

    def test_settings_fallback_version_matches_marketing_version(self) -> None:
        settings_swift = (ROOT / "Sources/WhiskersAndWings/SettingsView.swift").read_text(encoding="utf-8")
        self.assertIn(f'"{generate_project.MARKETING_VERSION}"', settings_swift)
        self.assertNotIn('"0.3.0"', settings_swift)

    def test_stock_apple_python3_runs_generate_project_cli(self) -> None:
        stock_python = Path("/usr/bin/python3")
        if not stock_python.is_file():
            self.skipTest("/usr/bin/python3 not present on this host")

        with tempfile.TemporaryDirectory(prefix="whiskers-stock-py-") as tmp:
            temp_root = Path(tmp)
            shutil.copytree(ROOT / "Sources", temp_root / "Sources")
            shutil.copy(ROOT / "PrivacyInfo.xcprivacy", temp_root / "PrivacyInfo.xcprivacy")
            shutil.copy(ROOT / "iOS-Info.plist", temp_root / "iOS-Info.plist")

            result = subprocess.run(
                [
                    str(stock_python),
                    str(ROOT / "generate_project.py"),
                    "--root",
                    str(temp_root),
                    "--team-id",
                    "TEAM123456",
                    "--bundle-id",
                    "com.example.whiskers",
                    "--build-number",
                    "42",
                ],
                capture_output=True,
                text=True,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            pbxproj = (temp_root / "WhiskersAndWings.xcodeproj/project.pbxproj").read_text(encoding="utf-8")
            self.assertIn('DEVELOPMENT_TEAM = "TEAM123456"', pbxproj)
            self.assertIn('WHISKERS_APP_BUNDLE_IDENTIFIER = "com.example.whiskers"', pbxproj)
            self.assertIn('CURRENT_PROJECT_VERSION = "42"', pbxproj)

    def test_macos_info_plist_category_and_synced_marketing_version(self) -> None:
        info = plistlib.loads((ROOT / "macOS-Info.plist").read_bytes())
        self.assertEqual(
            info.get("LSApplicationCategoryType"),
            "public.app-category.puzzle-games",
        )
        self.assertEqual(
            info.get("CFBundleShortVersionString"),
            generate_project.MARKETING_VERSION,
        )


if __name__ == "__main__":
    unittest.main()
