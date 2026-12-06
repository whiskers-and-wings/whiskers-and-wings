"""Exercise build.sh and test.sh in an isolated HOME with spaces in paths."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]

STUB_TOOL = r'''
import json, os, pathlib, sys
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
            ["bash", str(self.root / name)],
            env=dict(self.env, **extra_env),
            capture_output=True,
            text=True,
        )

    def read_calls(self) -> list[dict]:
        return [
            json.loads(line)
            for line in self.calls.read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]

    def test_build_uses_external_products_intermediates_and_caches(self) -> None:
        result = self.run_script("build.sh")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(self.binary.is_file(), "Mac bundle must be built outside workspace")
        self.assertEqual(self.binary.read_bytes(), b"fixture executable")
        self.assertTrue((self.bundle / "Contents/Info.plist").is_file())
        self.assertTrue((self.bundle / "Contents/Resources/PrivacyInfo.xcprivacy").is_file())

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
        self.assertEqual(calls[-1]["args"], ["Tests/check_signing.py", str(self.bundle), "--basic"])
        self.assertIn(str(self.bundle), result.stdout)

    def test_signing_or_verification_failure_fails_closed(self) -> None:
        for setting in ("SIGN_FAILURE", "CHECK_FAILURE"):
            with self.subTest(setting=setting):
                result = self.run_script("build.sh", **{setting: "7"})
                self.assertEqual(result.returncode, 7, result.stderr)
                self.assertNotIn("Built:", result.stdout)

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


if __name__ == "__main__":
    unittest.main()
