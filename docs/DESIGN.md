# Bubble Pop — Design & Status

## Environment Architecture (Lessons Applied from `still-soundscapes`)

This workspace starts clean with the hard-won operational fixes from `../still-soundscapes`:

1. **Single flat Git repository + local-only Beads:** One Git root at repository top level (no nested `app/.git` checkout). Beads (`bd`, prefix `bubble`) uses embedded Dolt with `export.auto: false`, `export.git-add: false`, and `/.beads/` ignored in `.gitignore` so zero `.beads/*` paths are tracked in Git.
2. **External build root (`~/Library/Developer/Projects/BubblePop/`):** macOS release bundles, SwiftPM intermediates, test scratch directories, Clang/SwiftPM caches, and Xcode iOS derived data all live outside the workspace. This prevents `com.apple.FinderInfo` extended attributes from reappearing on `.app` bundles and breaking `codesign --verify --strict`.
3. **Fail-closed build & signing checks:** `build.sh` runs `xattr -cr`, signs the bundle, and validates with `Tests/check_signing.py`. `Tests/test_build_paths.py` exercises `build.sh` and `test.sh` in an isolated `HOME` with spaces in paths and stubbed binaries to enforce zero workspace leakage and fail-closed exit behavior.
4. **Declarative iOS/iPadOS project generation:** `generate_project.py` generates `BubblePop.xcodeproj` deterministically from `Sources/` without third-party generators or hand-edited `pbxproj` files.
5. **Headless core + offscreen UI verification:** `Sources/BubbleCore` has zero UI dependencies and runs deterministically via `bash test.sh`. `BubblePopApp` supports `--screenshot <file.png>` on macOS, and `Tests/ProductUI.swift` renders offscreen snapshots across Light/Dark, narrow/wide, and Large Text layouts with Vision OCR assertions.
6. **Agent workflow hygiene:** `AGENTS.md`, `.agents/skills/` (`apple-build-verify`, `evidence-workflow`), and local `.pi/{plans,evidence,research,reviews}` directories guide plan-first, red/green evidence-backed development and independent cold review.

## Module Layout

- `Sources/BubbleCore/` — Pure deterministic game logic & PRNG (no SwiftUI/AppKit/UIKit imports).
- `Sources/BubblePop/` — Shared SwiftUI app for macOS 14+ and iOS/iPadOS 17+.
- `Tests/BubbleCoreTests/` — Fast headless XCTest suite for `BubbleCore`.
- `Tests/test_*.py` — Python unittest fixtures covering external build paths, signing/xattr validation, and deterministic Xcode project generation.
- `Tests/ProductUI.swift` — Standalone offscreen macOS snapshot + Vision OCR harness.

## Phase Status

- **Phase 0 (Environment Setup):** Complete once initial verification gates pass.
- **Phase 1+ (Game Design & Implementation):** Not started. Pending gameplay specification and design plan in `.pi/plans/`.

## Explicit Limits

- No gameplay, rendering, audio, or haptics implemented yet.
- Physical iPhone/iPad signing, VoiceOver, and interactive playtesting remain unverified.
