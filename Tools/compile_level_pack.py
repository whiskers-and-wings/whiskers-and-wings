#!/usr/bin/env python3
"""Stdlib-only TOML -> validated LevelSpec JSON pack compiler for Whiskers & Wings (Python 3.11+)."""
from __future__ import annotations

import argparse
import json
import sys
from collections import deque
from pathlib import Path

try:
    import tomllib
except ImportError as exc:
    raise SystemExit("Python 3.11+ (with stdlib tomllib) is required to compile TOML packs.") from exc

VALID_TOKENS = set("RBGYPOrbgypos#*XWw~@&CMV123456DEFadfhj+-.")
MATCHABLE_TOKENS = set("RBGYPO123456CMVDEFadfhj+-")
VALID_OBJECTIVES = {"clearAll", "rescueLanterns", "shotLimit", "clearTopRow"}
REQUIRED_LEVEL_KEYS = ("id", "world", "name", "shotBudget", "starThresholds", "allowSpecials", "specialProbability", "parShots", "rows")


def _neighbors(row: int, col: int, parity: int, row_count: int) -> list[tuple[int, int]]:
    is_short = ((row + parity) & 1) == 1
    dr_left = 0 if is_short else -1
    dr_right = 1 if is_short else 0
    out: list[tuple[int, int]] = []
    for nr, nc in (
        (row - 1, col + dr_left),
        (row - 1, col + dr_right),
        (row, col - 1),
        (row, col + 1),
        (row + 1, col + dr_left),
        (row + 1, col + dr_right),
    ):
        if 0 <= nr < row_count:
            max_cols = 10 if ((nr + parity) & 1) == 1 else 11
            if 0 <= nc < max_cols:
                out.append((nr, nc))
    return out


def validate_and_normalize_level(level: dict) -> tuple[dict | None, list[str]]:
    issues: list[str] = []
    if not isinstance(level, dict):
        return None, ["Level entry must be a table"]

    for key in REQUIRED_LEVEL_KEYS:
        if key not in level:
            issues.append(f"Stage {level.get('id', '?')}: missing required key {key!r}")
    if issues:
        return None, issues

    stage_id = level["id"]
    if not isinstance(stage_id, int) or isinstance(stage_id, bool) or stage_id < 1 or stage_id > 100_000:
        issues.append(f"Stage {stage_id!r}: id must be an integer in 1..100000")
        return None, issues

    world = level["world"]
    if not isinstance(world, int) or isinstance(world, bool) or world not in (0, 1, 2):
        issues.append(f"Stage {stage_id}: world must be 0, 1, or 2")

    name = level["name"]
    if not isinstance(name, str) or not name.strip():
        issues.append(f"Stage {stage_id}: name must be a non-empty string")

    raw_parity = level.get("initialParity", 0)
    if not isinstance(raw_parity, int) or isinstance(raw_parity, bool) or raw_parity not in (0, 1):
        issues.append(f"Stage {stage_id}: initialParity must be 0 or 1")
        parity = 0
    else:
        parity = raw_parity

    rows = level["rows"]
    if not isinstance(rows, list) or not rows or not all(isinstance(r, str) for r in rows):
        issues.append(f"Stage {stage_id}: rows must be a non-empty array of strings")
        return None, issues
    if len(rows) > 24:
        issues.append(f"Stage {stage_id}: row count {len(rows)} exceeds 24-row tall limit")

    grid: dict[tuple[int, int], str] = {}
    has_matchable = False
    for r_idx, raw in enumerate(rows):
        tokens = "".join(ch for ch in raw if not ch.isspace())
        expected = 10 if ((r_idx + parity) & 1) == 1 else 11
        if len(tokens) != expected:
            issues.append(f"Stage {stage_id} row {r_idx}: expected {expected} tokens, got {len(tokens)}")
            continue
        for c_idx, ch in enumerate(tokens):
            if ch not in VALID_TOKENS:
                issues.append(f"Stage {stage_id} row {r_idx} col {c_idx}: unknown token {ch!r}")
                continue
            if ch != ".":
                grid[(r_idx, c_idx)] = ch
                if ch in MATCHABLE_TOKENS:
                    has_matchable = True

    if not grid:
        issues.append(f"Stage {stage_id}: layout must not be empty")
    elif not has_matchable:
        issues.append(f"Stage {stage_id}: stage must contain at least one matchable color")

    # Cloud-aware BFS ceiling anchoring check matching LevelValidator.swift / HexGrid.floatingCoords().
    if grid:
        anchored: set[tuple[int, int]] = set()
        queue: deque[tuple[int, int]] = deque()
        for coord, tok in grid.items():
            if coord[0] == 0 or tok == "~":
                anchored.add(coord)
                queue.append(coord)
        while queue:
            cr, cc = queue.popleft()
            for nb in _neighbors(cr, cc, parity, len(rows)):
                if nb in grid and nb not in anchored:
                    anchored.add(nb)
                    queue.append(nb)
        floating = len(grid) - len(anchored)
        if floating > 0:
            issues.append(f"Stage {stage_id}: unanchored floating bubbles: {floating}")

    shot_budget = level["shotBudget"]
    if not isinstance(shot_budget, int) or isinstance(shot_budget, bool) or not (1 <= shot_budget <= 500):
        issues.append(f"Stage {stage_id}: shotBudget must be an integer in 1..500")

    par_shots = level["parShots"]
    if not isinstance(par_shots, int) or isinstance(par_shots, bool) or not (1 <= par_shots <= 500):
        issues.append(f"Stage {stage_id}: parShots must be an integer in 1..500")

    allow_specials = level["allowSpecials"]
    if not isinstance(allow_specials, bool):
        issues.append(f"Stage {stage_id}: allowSpecials must be a boolean")

    spec_prob = level["specialProbability"]
    if not isinstance(spec_prob, (int, float)) or isinstance(spec_prob, bool) or not (0.0 <= float(spec_prob) <= 1.0):
        issues.append(f"Stage {stage_id}: specialProbability must be a number in 0.0..1.0")

    ceiling_drop = level.get("ceilingDropInterval", None)
    if ceiling_drop is not None and (not isinstance(ceiling_drop, int) or isinstance(ceiling_drop, bool) or not (1 <= ceiling_drop <= 500)):
        issues.append(f"Stage {stage_id}: ceilingDropInterval must be null or integer in 1..500")

    stars = level["starThresholds"]
    if (
        not isinstance(stars, list)
        or len(stars) != 3
        or not all(isinstance(s, int) and not isinstance(s, bool) and 1 <= s <= 100_000_000 for s in stars)
        or not (stars[0] < stars[1] < stars[2])
    ):
        issues.append(f"Stage {stage_id}: starThresholds must be 3 strictly ascending integers in 1..100000000")

    objective_kind = level.get("objectiveKind", "clearAll")
    if not isinstance(objective_kind, str) or objective_kind not in VALID_OBJECTIVES:
        issues.append(f"Stage {stage_id}: unknown objectiveKind {objective_kind!r}")

    lantern_coords = level.get("lanternCoords", [])
    normalized_lanterns: list[dict[str, int]] = []
    if not isinstance(lantern_coords, list):
        issues.append(f"Stage {stage_id}: lanternCoords must be an array")
    else:
        for entry in lantern_coords:
            if (
                not isinstance(entry, dict)
                or not isinstance(entry.get("row"), int)
                or isinstance(entry.get("row"), bool)
                or not isinstance(entry.get("col"), int)
                or isinstance(entry.get("col"), bool)
            ):
                issues.append(f"Stage {stage_id}: invalid lanternCoord {entry!r}")
                continue
            r, c = entry["row"], entry["col"]
            normalized_lanterns.append({"row": r, "col": c})
            if objective_kind == "rescueLanterns":
                tok = grid.get((r, c))
                if tok is None:
                    issues.append(f"Stage {stage_id}: lantern target ({r},{c}) missing from layout")
                elif tok in ("#", "@", "&"):
                    issues.append(f"Stage {stage_id}: lantern target ({r},{c}) cannot be unbreakable blocker")

    if objective_kind == "rescueLanterns" and not normalized_lanterns:
        issues.append(f"Stage {stage_id}: rescueLanterns requires >= 1 lanternCoords entry")
    elif objective_kind in ("clearAll", "shotLimit"):
        for (r, c), tok in grid.items():
            if r == 0 and tok in ("#", "@", "&"):
                issues.append(f"Stage {stage_id}: unbreakable row-0 blocker at ({r},{c})")
    elif objective_kind == "clearTopRow":
        if not any(r == 0 for r, _ in grid.keys()):
            issues.append(f"Stage {stage_id}: clearTopRow requires row-0 cells")

    if issues:
        return None, issues

    normalized = {
        "id": stage_id,
        "world": world,
        "name": name,
        "shotBudget": shot_budget,
        "ceilingDropInterval": ceiling_drop,
        "objectiveKind": objective_kind,
        "lanternCoords": normalized_lanterns,
        "starThresholds": stars,
        "allowSpecials": allow_specials,
        "specialProbability": float(spec_prob),
        "parShots": par_shots,
        "initialParity": parity,
        "rows": ["".join(ch for ch in r if not ch.isspace()) for r in rows],
    }
    return normalized, []


def validate_level(level: dict) -> list[str]:
    _, issues = validate_and_normalize_level(level)
    return issues


def validate_pack(data: dict) -> tuple[dict | None, list[str]]:
    issues: list[str] = []
    schema_version = data.get("schemaVersion", None)
    if not isinstance(schema_version, int) or isinstance(schema_version, bool) or schema_version != 1:
        issues.append(f"schemaVersion must be integer 1, got {schema_version!r}")
    pack_id = data.get("packId", "")
    if not isinstance(pack_id, str) or not pack_id.strip():
        issues.append("packId must be a non-empty string")
    raw_levels = data.get("levels", [])
    if not isinstance(raw_levels, list) or not raw_levels:
        issues.append("levels must be a non-empty array")
        return None, issues

    seen_ids: set[int] = set()
    normalized_levels: list[dict] = []
    for raw in raw_levels:
        norm, lvl_issues = validate_and_normalize_level(raw)
        issues.extend(lvl_issues)
        if norm is not None:
            sid = norm["id"]
            if sid in seen_ids:
                issues.append(f"Duplicate level id {sid}")
            else:
                seen_ids.add(sid)
                normalized_levels.append(norm)

    if issues:
        return None, issues
    return {
        "schemaVersion": 1,
        "packId": pack_id.strip(),
        "levels": normalized_levels,
    }, []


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
    pack, errors = validate_pack(data)
    if errors or pack is None:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 1

    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(pack, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {len(pack['levels'])} validated levels to {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
