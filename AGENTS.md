# Whiskers & Wings — Agent Operating Rules

This workspace applies the agent environment and engineering lessons learned from `../still-soundscapes` to **Whiskers & Wings**, a native Apple (Swift / SwiftUI for iOS 17+, iPadOS 17+, macOS 14+) *Wingspan*-inspired animal-sanctuary bubble shooter.

---

## 1. Repository & Issue Tracking Hygiene

- **Single flat Git root:** Keep one Git repository at the workspace root. Never create a nested `.git` checkout (e.g., `app/.git`); nested repos break session binding, Beads discovery, and closeout checks.
- **Local-only Beads (`.beads/`):** Issue tracking uses local embedded Dolt (`bd`, prefix `bubble`). `.beads/` is gitignored (`/.beads/` in `.gitignore`) with `export.auto: false` and `export.git-add: false`.
  - Keep **zero** `.beads/*` files tracked in Git (`git ls-files .beads` must stay empty).
  - Never rewrite Beads history, spoof ownership, or force-close unfinished work.
- **Local agent artifacts (`.pi/`):** Store design plans in `.pi/plans/`, red/green verification logs and hashes in `.pi/evidence/<bead-id>/`, research notes in `.pi/research/`, and cold review packets/findings in `.pi/reviews/`. Keep `.pi/` gitignored.

---

## 2. Build, Signing & External Output Rules

- **External Mac build root:** All macOS build products, SwiftPM intermediates, and Clang/SwiftPM caches MUST live outside the source workspace under:
  - Root: `~/Library/Developer/Projects/WhiskersAndWings/`
  - App bundle: `~/Library/Developer/Projects/WhiskersAndWings/Build/Products/Release/WhiskersAndWings.app`
  - Intermediates: `~/Library/Developer/Projects/WhiskersAndWings/Build/Intermediates.noindex`
  - Test scratch: `~/Library/Developer/Projects/WhiskersAndWings/Build/TestIntermediates.noindex`
  - Caches: `~/Library/Developer/Projects/WhiskersAndWings/Cache/{clang,swiftpm}`
  - iOS derived data: `~/Library/Developer/Projects/WhiskersAndWings/Build/{Simulator,Device}`
- **Why external builds matter:** Building `.app` bundles inside managed or Finder-indexed folders causes `com.apple.FinderInfo` extended attributes to reappear on the bundle root and fail `codesign --verify --strict`.
- **Fail-closed signing:** Strip extended attributes (`xattr -cr`) before signing, sign the bundle, and verify with `Tests/check_signing.py` (which enforces `codesign --verify --strict` and checks for stray FinderInfo/xattrs). Never report a build as successful if signing or verification fails.
- **No hand-edited `.xcodeproj`:** `WhiskersAndWings.xcodeproj` is generated deterministically from `Sources/` via `python3 generate_project.py` and stays gitignored.
- **Preserve working candidates:** Before overwriting an existing verified `WhiskersAndWings.app` candidate during a risky iteration, back up the prior bundle (e.g., with `ditto` under `~/Library/Developer/Projects/WhiskersAndWings/Backups/<bead-id>/`) and record SHA-256 hashes.

---

## 3. Architecture & Quality Constraints

- **Portable deterministic core (`Sources/WhiskersCore`):**
  - Keep hex-grid geometry, aim/ricochet ballistics, snap rules, match-3+ flood fill, ceiling-anchor / floating-bubble drop detection, seeded PRNG, 30 animal facts, level state, and scoring pure Swift (no AppKit/UIKit/SwiftUI dependencies) so every rule is fast, deterministic, and headless-testable.
  - Seed randomness explicitly (deterministic PRNG such as SplitMix64/Xoshiro256++ or equivalent) so replays, level generation, and bug reproducers are bit-exact for a given seed and input sequence.
- **Native Apple shell (`Sources/WhiskersAndWings`):**
  - Shared SwiftUI app targeting macOS 14+ and iOS/iPadOS 17+ (universal iPhone + iPad).
  - Support `--screenshot <file.png>` on macOS so offscreen/automated visual checks can render deterministic UI snapshots without manual clicking.
  - Keep all interactive controls accessible (VoiceOver actions & announcements, Reduce Motion, Differentiate Without Color, Increase Contrast, 44×44pt hit targets, Full Keyboard Access on Mac, Dynamic Type resilience, Light and Dark modes).
- **Real-time audio safety (`Sources/WhiskersAudioDSP`):**
  - Keep the procedural C11 render callback strictly real-time safe: preallocated state, lock-free SPSC queues/atomics, no allocations, locks, Objective-C messaging, or logging on the audio thread, plus denormal flushing and clipping headroom.
- **Zero hidden dependencies:** Stay offline, private, and dependency-free by default (no accounts, analytics, ads, or network calls).

---

## 4. Verification, Evidence & Honest Claims

- **Plan first:** For non-trivial changes, write a concise design plan in `.pi/plans/YYYY-MM-DD-<topic>.md` covering outcome, scope, preservation invariants, verification commands, and stop conditions.
- **Evidence-driven TDD:**
  - Observe failing (`red`) tests before implementing fixes or features, then observe passing (`green`) tests.
  - Save logs and artifacts under `.pi/evidence/<bead-id>/`.
- **Separate silent offline gates from live/device verification:**
  - **Silent offline gates** (safe anytime, never play audio or hijack active windows):
    - `bash test.sh` (Swift core unit tests + Python build-path / signing / project-generator tests)
    - `bash build.sh` (external Mac release build + strict signing check)
    - `bash run-simulator.sh --build-only` (generated Xcode project iOS Simulator compile check)
    - Offscreen UI snapshot + OCR verification (`Tests/ProductUI.swift`)
  - **Live / physical-device checks** (separate evidence, never implied by offline passes):
    - Subjective game feel, aiming precision, frame pacing, haptics, audio auditioning, VoiceOver, and physical iPhone/iPad deployment (`run-device.sh`).
- **Truthful reporting:** State explicitly what was verified and what remains unverified. Never claim device behavior, subjective quality, or visual polish without directly observing it.
- **Cold review before major milestones:** Run an independent review pass over the scoped diff and evidence (recording findings and resolution in `.pi/reviews/<id>/`).

---

## 5. Living Documentation

Keep these documents current as phases land:
- `docs/REQUIREMENTS.md` — concise, platform-independent contract of behavior and invariants.
- `docs/DESIGN.md` — architecture, key engineering decisions, current phase status, and explicit verification limits.
