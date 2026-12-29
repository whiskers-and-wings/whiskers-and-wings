#!/usr/bin/env python3
"""Stdlib-only TOML -> validated LevelSpec JSON pack compiler for Whiskers & Wings (Python 3.11+)."""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

try:
    import tomllib
except ImportError as exc:
    raise SystemExit("Python 3.11+ (with stdlib tomllib) is required to compile TOML packs.") from exc

VALID_TOKENS = set("RBGYPOrbgypos#*XWw~@&CMV123456DEFadfhj+-.")


def validate_level(level: dict) -> list[str]:
    issues: list[str] = []
    stage_id = int(level.get("id", 0))
    rows = level.get("rows", [])
    parity = int(level.get("initialParity", 0)) & 1
    if not rows:
        return [f"Stage {stage_id}: rows must not be empty"]
    for r_idx, raw in enumerate(rows):
        tokens = "".join(ch for ch in raw if not ch.isspace())
        expected = 10 if ((r_idx + parity) & 1) == 1 else 11
        if len(tokens) != expected:
            issues.append(f"Stage {stage_id} row {r_idx}: expected {expected} tokens, got {len(tokens)}")
        for ch in tokens:
            if ch not in VALID_TOKENS:
                issues.append(f"Stage {stage_id} row {r_idx}: unknown token {ch!r}")
    if int(level.get("shotBudget", 0)) <= 0:
        issues.append(f"Stage {stage_id}: shotBudget must be > 0")
    stars = level.get("starThresholds", [])
    if len(stars) != 3 or not (stars[0] < stars[1] < stars[2]):
        issues.append(f"Stage {stage_id}: starThresholds must be 3 strictly ascending integers")
    return issues


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path, help="Input TOML level pack file")
    parser.add_argument(
        "--out",
        type=Path,
        default=Path("Sources/WhiskersCore/Resources/curated_campaign.json"),
        help="Output JSON pack path",
    )
    args = parser.parse_args()

    data = tomllib.loads(args.input.read_text(encoding="utf-8"))
    levels = data.get("levels", [])
    pack = {
        "schemaVersion": int(data.get("schemaVersion", 1)),
        "packId": str(data.get("packId", "custom-pack")),
        "levels": levels,
    }
    errors: list[str] = []
    for lvl in levels:
        errors.extend(validate_level(lvl))
    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 1

    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(pack, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {len(levels)} validated levels to {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
