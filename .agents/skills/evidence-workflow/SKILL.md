---
name: evidence-workflow
description: >-
  Runbook for the still-soundscapes Beads + .pi/ plan, red/green TDD evidence,
  preservation verification, and cold review workflow. Use when starting a new feature
  or bugfix task, recording verification logs, or preparing a milestone for review and closeout.
---

# Evidence-Driven Agent Workflow

## 1. Track Work in Local-Only Beads

- Create or inspect issues with `bd create`, `bd list`, `bd show <id>`.
- Claim active work with `bd update <id> --claim` (or `--status in_progress`).
- Never commit `.beads/` files (`git ls-files .beads` must always be empty).

## 2. Plan Before Non-Trivial Edits

Write a concise plan in `.pi/plans/YYYY-MM-DD-<topic>.md` containing:
- **Issue & Scope:** Bead ID, exact files in scope, and explicit non-goals.
- **Preservation:** Existing behaviors, files, or bundles that must remain untouched.
- **Verification commands:** Exact silent commands to run for red, green, and final gates.
- **Stop conditions:** When to pause and ask the user rather than guessing.

## 3. Red / Green Evidence Capture

Store per-task artifacts in `.pi/evidence/<bead-id>/`:
- `red-*.log` — failing test output before implementation.
- `green-*.log` — passing test output after implementation.
- `final-*.log` — full gate logs on the final staged candidate.
- `report.md` — concise summary of changes, verified gates, and explicit remaining limits (e.g., physical iPhone playtesting, subjective feel, VoiceOver).

## 4. Independent Cold Review

Before closing a major feature or architectural change:
- Review the scoped diff and evidence from a fresh perspective (or via a read-only review subagent).
- Focus on invariants, edge cases (wall ricochets, hex-grid parity, floating-cluster disconnect, boundary/off-by-one errors, state persistence), and regressions.
- Record findings and resolution under `.pi/reviews/<bead-id>/`.

## 5. Closeout

- Confirm `git status` contains only task-owned source/docs/test changes and zero `.beads/` or build artifacts.
- Update `docs/REQUIREMENTS.md` and `docs/DESIGN.md` if contracts or architecture changed.
- Record evidence summary and explicit unverified limits in the Bead (`bd update <id> --notes ...`) and close when complete (`bd close <id>`).
