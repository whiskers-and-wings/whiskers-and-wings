# Bubble Pop — Design & Implementation Status

## Architecture Overview

Bubble Pop is a native, offline, dependency-free Swift / SwiftUI classic Bubble Shooter (Puzzle Bobble / Bust-A-Move style) for macOS 14+ and iOS/iPadOS 17+ (universal iPhone + iPad), applying the engineering and agent-workflow lessons from `../still-soundscapes`.

### Modules
- **`Sources/BubbleCore/` (Pure Swift, zero UI/AVFoundation imports):**
  - `DeterministicRNG.swift` — SplitMix64 seeding + Xoshiro256++ PRNG for bit-exact replays, seeded Endless runs, and unit tests.
  - `BubbleTypes.swift` — Data models (`BubbleColor`, `BubbleKind`, `HexCoord`, `GameMode`, `WorldTheme`, `StageDefinition`, `ShotResolution`, `PlayerProgress`, `GamePreferences`).
  - `HexGrid.swift` — Tall 11-column × 23-row alternating hex grid (`11`/`10`, `dangerRow = 23`, giving 10–12 starting rows + 11–13 open rows below), parity-preserving Endless top-row push (`parityOffset ^= 1`), nearest-supported empty-cell snapping, match-3+ flood fill with Rainbow wildcard multi-cluster bridging, Bomb 1-ring blast (destroying Stone blockers), and ceiling-anchor BFS floating detachment.
  - `Ballistics.swift` — Sub-stepped continuous projectile motion, exact wall reflections, forgiving `0.88 * diameter` corridor collision, pull-down cancel angle guard, and 1-wall-bounce aim guide raycast.
  - `StageCatalog.swift` — 30 curated, ceiling-anchored Puzzle stages sculpted 10–12 rows deep × 11/10 columns across 3 themed worlds (*Coastal Glass*, *Prism Cavern*, *Deep Cosmos*).
  - `GameEngine.swift` — Deterministic Puzzle & Endless state machine, remaining-color queue filtering, seeded low-probability Rainbow/Bomb spawning, exponential drop bonus, combo multiplier, star rating, and ceiling/miss pressure tracking.
- **`Sources/BubbleAudioDSP/` (Pure C11 real-time-safe procedural SFX):**
  - `BubbleAudioDSP.h` / `BubbleAudioDSP.c` / `module.modulemap` — Preallocated 16-voice procedural synthesizer with lock-free 64-slot `_Atomic` SPSC event ring (`memory_order_release` / `memory_order_acquire`), explicit denormal flushing, soft-knee headroom ceiling (`< 0.92` linear), and 10 synthesized sound effects (launch, bounce, snap, pentatonic combo pop, drop cascade, bomb, ceiling rumble, swap, win, lose). Zero bundled audio files; zero callback allocations or locks.
- **`Sources/BubblePop/` (Shared SwiftUI App):**
  - `BubblePalette.swift` — Tactile Modern Glassy Arcade rendering for Light & Dark modes, world backdrops, glossy specular spheres, metallic riveted Stone blockers, animated Rainbow/Bomb shaders, and colorblind-safe geometric inner symbols (`Subtle` / `High Contrast` / `Off`).
  - `AppState.swift` — `@MainActor` state & `UserDefaults` persistence (`bubblepop.progress.v1`, `bubblepop.settings.v1`), frame-clamped animation stepping, pop bursts, gravity-falling drops, floating score callouts, and micro-shake.
  - `BubbleCanvasView.swift` — `Canvas` + `TimelineView` playfield with drag-to-aim/release-to-fire (drag below cannon to cancel), macOS mouse hover, 1-bounce dotted guide, and accessible Next/Swap control.
  - `HomeView.swift`, `WorldSelectView.swift`, `SettingsView.swift`, `GameScreenView.swift`, `ContentView.swift`, `BubblePopApp.swift` — Full navigation, 3-world 30-stage selector, Settings with live colorblind preview, macOS keyboard controls (`←`/`→`, `↑`/`Return`, `Space`/`Tab`, `P`/`Esc`, `R`), Pause/Win/Loss overlays, and `--screenshot <file.png>` headless capture.
  - `SoundEffectsEngine.swift` & `HapticsController.swift` — Lazy-started `AVAudioEngine` + `AVAudioSourceNode` capturing ONLY the opaque C synth pointer (`OpaquePointer`), plus iOS `UIImpactFeedbackGenerator` / `UINotificationFeedbackGenerator` (no-op on macOS).

## Build, Signing & Environment Hygiene
- Single flat Git root; local-only embedded-Dolt Beads (`/.beads/` gitignored, `export.auto: false`, `export.git-add: false`, zero tracked `.beads/*` files).
- External build root `~/Library/Developer/Projects/BubblePop/` for all macOS `.app` bundles, SwiftPM intermediates, test scratch, Clang/SwiftPM caches, and Xcode iOS derived data.
- Declarative `generate_project.py` produces `BubblePop.xcodeproj` deterministically (gitignored).
- Fail-closed `Tests/check_signing.py` enforces `codesign --verify --strict` and rejects stray `com.apple.FinderInfo` / `com.apple.ResourceFork` extended attributes.

## Phase Status
- **Phase 0 (Environment Setup):** Complete.
- **Phase 1 (`bubble-oz2` — `BubbleCore` & 30 Stages):** Complete & verified (20/20 unit tests).
- **Phase 2 (`bubble-mji` — SwiftUI Canvas UI & Controls):** Complete & verified (7/7 `ProductUI.swift` Vision OCR snapshots visually inspected across Light/Dark/iPad/Large Text).
- **Phase 3 (`bubble-1z0` — Procedural Audio DSP, iOS Haptics & Cold Review):** Complete & offline-verified (27/27 Swift tests including 44.1/48/96 kHz DSP, saturation, and cold-review regressions; 7/7 Python tests; ASan/UBSan `-Wall -Wextra -Werror`; macOS Release strict signing; iOS Simulator compile; 7/7 `ProductUI.swift` OCR snapshots; all 11 independent cold-review findings resolved).

## Explicit Verification Limits
- **Verified offline:** Core rules, hex parity, all 30 stage anchor invariants, persistence fallback, procedural DSP determinism/headroom/sanitizers, external build paths, strict macOS ad-hoc signing, iOS Simulator compile, and offscreen macOS Vision OCR snapshots.
- **Not yet verified (requires interactive / physical-device check):** Subjective aiming feel and game balance across all 30 stages, live speaker/headphone audio auditioning, real-time Instruments audio-thread profiling, physical iOS haptics and device signing/deployment (`run-device.sh`), and live VoiceOver navigation.
