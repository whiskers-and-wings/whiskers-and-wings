# Whiskers & Wings — Agent Operating Rules

Native Apple (Swift / SwiftUI for iOS 17+, iPadOS 17+, macOS 14+) *Wingspan*-inspired animal-sanctuary bubble shooter. Detailed build paths, signing steps, and verification gates live in [docs/BUILD_AND_VERIFICATION.md](docs/BUILD_AND_VERIFICATION.md).

## Repository & Planning Hygiene

- **Single flat Git root:** Keep one Git repository at the workspace root; never create nested `.git` checkouts (e.g., `app/.git`).
- **Plans & follow-ups:** Store design plans under `docs/plans/YYYY-MM-DD-<topic>.md` and log open loose ends in `.agents/FOLLOWUPS.md` (gitignored).
- **Living docs:** Keep [docs/REQUIREMENTS.md](docs/REQUIREMENTS.md) (behavior/invariants contract), [docs/DESIGN.md](docs/DESIGN.md) (architecture, decisions, status, verification limits), and [docs/BUILD_AND_VERIFICATION.md](docs/BUILD_AND_VERIFICATION.md) current as phases land.

## Build & Signing Invariants

- **External Mac build root:** Keep all macOS build products, intermediates, and Clang/SwiftPM caches under `~/Library/Developer/Projects/WhiskersAndWings/` (never inside the workspace; prevents FinderInfo xattrs breaking signing).
- **Fail-closed signing:** Run `xattr -cr` before signing, sign, and verify with `Tests/check_signing.py` (`codesign --verify --strict`). Back up prior verified bundles via `ditto` before risky overwrites.
- **Generated Xcode project:** Never hand-edit `WhiskersAndWings.xcodeproj`; regenerate via `python3 generate_project.py` (gitignored).

## Architecture & Quality Constraints

- **Portable deterministic core (`Sources/WhiskersCore`):** Pure Swift (no AppKit/UIKit/SwiftUI) for hex-grid geometry, aim/ricochet ballistics, snap rules, match-3+ flood fill, ceiling-anchor / drop detection, seeded PRNG (SplitMix64/Xoshiro256++ or equivalent), 30 animal facts, level state, and scoring. Replays and bug repros must be bit-exact per seed/input.
- **Native Apple shell (`Sources/WhiskersAndWings`):** Universal iPhone/iPad + macOS 14+. Support `--screenshot <file.png>` on macOS for deterministic offscreen checks. Keep all controls accessible (VoiceOver, Reduce Motion, Differentiate Without Color, Increase Contrast, 44×44pt targets, Full Keyboard Access, Dynamic Type, Light/Dark modes).
- **Real-time audio safety (`Sources/WhiskersAudioDSP`):** C11 render callback must stay strictly real-time safe — preallocated state, lock-free SPSC/atomics, no allocations/locks/ObjC/logging on the audio thread, denormal flushing, clipping headroom.
- **Zero hidden dependencies:** Offline, private, dependency-free by default (no accounts, analytics, ads, or network calls).

## Verification & Honest Claims

- **TDD:** Write/observe failing (`red`) tests before implementing fixes/features, then observe passing (`green`) tests.
- **Offline gates:** `bash test.sh`, `bash build.sh`, `bash run-simulator.sh --build-only`, and `Tests/ProductUI.swift` (details in [docs/BUILD_AND_VERIFICATION.md](docs/BUILD_AND_VERIFICATION.md)).
- **Live/device checks** (game feel, haptics, audio auditioning, VoiceOver, `run-device.sh`) require separate observed evidence — never imply them from offline passes.
- Run an independent review pass over the scoped diff and evidence before major milestones.
