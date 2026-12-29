"""Verify Tools/compile_level_pack.py validates schema, IDs, objectives, lanterns, and Cloud-BFS anchors."""
from __future__ import annotations

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "Tools"))
import compile_level_pack  # noqa: E402


class CompileLevelPackTests(unittest.TestCase):
    def _valid_level(self, stage_id: int = 1, **overrides) -> dict:
        lvl = {
            "id": stage_id,
            "world": 0,
            "name": "Smoke",
            "shotBudget": 25,
            "starThresholds": [1000, 2500, 5000],
            "allowSpecials": True,
            "specialProbability": 0.08,
            "parShots": 20,
            "rows": [
                "RRBBGGYYPPR",
                "RBGPYOWw~@",
            ],
        }
        lvl.update(overrides)
        return lvl

    def test_minimal_valid_toml_compiles_with_normalized_swift_fields(self) -> None:
        with tempfile.TemporaryDirectory(prefix="whiskers-pack-test-") as td:
            toml_path = Path(td) / "pack.toml"
            out_path = Path(td) / "pack.json"
            toml_path.write_text(
                'schemaVersion = 1\n'
                'packId = "unit-test"\n'
                '[[levels]]\n'
                'id = 1\n'
                'world = 0\n'
                'name = "Smoke"\n'
                'shotBudget = 25\n'
                'starThresholds = [1000, 2500, 5000]\n'
                'allowSpecials = true\n'
                'specialProbability = 0.08\n'
                'parShots = 20\n'
                'rows = ["RRBBGGYYPPR", "RBGPYOWw~@"]\n',
                encoding="utf-8",
            )
            proc = subprocess.run(
                [sys.executable, str(ROOT / "Tools/compile_level_pack.py"), str(toml_path), "--out", str(out_path)],
                capture_output=True,
                text=True,
            )
            self.assertEqual(proc.returncode, 0, proc.stderr)
            pack = json.loads(out_path.read_text(encoding="utf-8"))
            self.assertEqual(pack["schemaVersion"], 1)
            lvl = pack["levels"][0]
            for required in ("id", "world", "name", "shotBudget", "ceilingDropInterval", "objectiveKind", "lanternCoords", "starThresholds", "allowSpecials", "specialProbability", "parShots", "initialParity", "rows"):
                self.assertIn(required, lvl)

    def test_rejects_malformed_schema_missing_fields_duplicates_and_unanchored_bubbles(self) -> None:
        _, errs = compile_level_pack.validate_pack({"schemaVersion": 99, "packId": "x", "levels": [self._valid_level()]})
        self.assertTrue(errs)

        _, errs = compile_level_pack.validate_pack({"schemaVersion": 1, "packId": "x", "levels": [{"id": 1, "rows": ["R" * 11], "shotBudget": 30, "starThresholds": [1, 2, 3]}]})
        self.assertTrue(errs)

        _, errs = compile_level_pack.validate_pack({"schemaVersion": 1, "packId": "x", "levels": [self._valid_level(1), self._valid_level(1)]})
        self.assertTrue(any("Duplicate" in e for e in errs))

        issues = compile_level_pack.validate_level(self._valid_level(objectiveKind="rescueLanterns", lanternCoords=[]))
        self.assertTrue(any("lanternCoords" in e for e in issues))

        issues = compile_level_pack.validate_level(self._valid_level(rows=["RRBBGGYYPPR", "..........", "...R..R...."]))
        self.assertTrue(any("floating" in e for e in issues))

        # Cloud anchor keeps row 2 valid even with empty row 1
        issues = compile_level_pack.validate_level(self._valid_level(rows=["RRBBGGYYPPR", "..........", "...~RR....."]))
        self.assertEqual(issues, [])

        # C12: upper bounds match Swift Int / SaveBounds limits.
        issues = compile_level_pack.validate_level(self._valid_level(ceilingDropInterval=9223372036854775807))
        self.assertTrue(any("ceilingDropInterval" in e for e in issues))
        issues = compile_level_pack.validate_level(self._valid_level(starThresholds=[1, 2, 9223372036854775808]))
        self.assertTrue(any("starThresholds" in e for e in issues))


if __name__ == "__main__":
    unittest.main()
