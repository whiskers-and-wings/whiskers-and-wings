# Bubble Pop — Platform-Independent Implementation Contract

Version 1 (Environment Bootstrap). Gameplay mechanics and level design will be specified in Phase 1; MUST means required.

## Environment & Engineering Invariants

1. **Native Apple targets:** Build a native Swift / SwiftUI app targeting macOS 14+ and iOS/iPadOS 17+ (universal iPhone and iPad). No third-party dependencies, accounts, ads, telemetry, or network calls.
2. **Portable deterministic simulation core (`Sources/BubbleCore`):** Keep hex-grid geometry, aim/ricochet physics, snapping, match-3+ pop detection, ceiling-anchor / floating-drop resolution, scoring, level progression, and seeded PRNG (`DeterministicRNG`) pure Swift with zero UI-framework imports. Identical seed and input sequence MUST reproduce identical board states.
3. **Declarative project generation:** Generate `BubblePop.xcodeproj` deterministically from `Sources/` via `python3 generate_project.py`. Never hand-edit `.xcodeproj/project.pbxproj`.
4. **External build products & strict signing:** Write all macOS build outputs, SwiftPM scratch/intermediates, compiler caches, and Xcode derived data under `~/Library/Developer/Projects/BubblePop/`. Strip extended attributes before signing and fail closed on `Tests/check_signing.py` (`codesign --verify --strict` + forbidden FinderInfo/ResourceFork check).
5. **Silent offline verification:** Keep deterministic core tests (`BubbleCoreTests`), build/signing/generator fixtures (`Tests/test_*.py`), offscreen UI snapshot + OCR verification (`Tests/ProductUI.swift`, `--screenshot <file.png>`), and unsigned iOS Simulator compilation (`run-simulator.sh --build-only`) silent and headless-safe.
6. **Truthful verification boundaries:** Automated offline suites do not certify subjective aiming feel, frame pacing, haptics, audio auditioning, VoiceOver, or physical-device installation; record those separately when tested.

## Gameplay Scope (Pending Phase 1 Design)

- Classic Bubble Shooter (Puzzle Bobble / Bust-A-Move style): aim cannon, wall ricochets, hex-grid bubble snapping, 3+ same-color pop clusters, detached floating-bubble drops, ceiling descent / win-loss states, score/combo tracking, and optional procedural sound effects + haptics.
- Detailed gameplay rules, visual style, controls, and level progression will be locked in during the Phase 1 design plan before implementation.
