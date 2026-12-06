# Whiskers & Wings — Design & Implementation Status

## Architecture Overview

**Whiskers & Wings** is a native, offline, dependency-free Swift / SwiftUI classic Bubble Shooter for macOS 14+ and iOS/iPadOS 17+ (universal iPhone + iPad), set across three *Wingspan*-inspired animal sanctuary worlds featuring **Rusty the Red Panda**, **Mochi the Cat**, and **Pip the Songbird**, with a 30-fact collectible naturalist Field Guide and comprehensive Apple Accessibility support.

### Modules
- **`Sources/WhiskersCore/` (Pure Swift, zero UI/AVFoundation imports):**
  - `DeterministicRNG.swift` — SplitMix64 seeding + Xoshiro256++ PRNG for bit-exact replays, seeded Endless runs, and unit tests.
  - `BubbleTypes.swift` — Data models (`BubbleColor`, `BubbleKind`, `HexCoord`, `GameMode`, `WorldTheme` [`.redPandaGrove`, `.sunlitCatLoft`, `.songbirdCanopy`], `CompanionMood`, `StageDefinition`, `ShotResolution`, `PlayerProgress`, `GamePreferences`).
  - `AnimalFacts.swift` — `AnimalFact` & `AnimalFactCatalog`: 30 verified naturalist field notes (10 Red Panda, 10 Cat, 10 Bird) with scientific binomials and deterministic `dailyFact(forDateKey:)`.
  - `HexGrid.swift` — Tall 11-column × 23-row alternating hex grid (`11`/`10`, `dangerRow = 23`, giving 10–12 starting rows + 11–13 open rows below), parity-preserving Endless top-row push (`parityOffset ^= 1`), nearest-supported empty-cell snapping, match-3+ flood fill with Rainbow wildcard bridging, Ice cracking, Lightning row clearing + chaining, Chameleon color cycling, Bomb 1-ring blast, ceiling-anchor BFS detachment, and 5 floor scoring buckets.
  - `Ballistics.swift` — Sub-stepped continuous projectile motion, piercing Fireball motion, exact wall reflections, forgiving `0.88 * diameter` corridor collision, pull-down cancel guard, and 1-wall-bounce aim guide raycast.
  - `StageCatalog.swift` — 30 curated, ceiling-anchored Puzzle stages sculpted 10–12 rows deep × 11/10 columns across *Red Panda Grove*, *Sunlit Cat Loft*, and *Songbird Canopy*.
  - `DailyChallenge.swift` — Offline deterministic Gregorian `YYYY-MM-DD` daily 11×23 stage generator and consecutive-day streak helper.
  - `GameEngine.swift` — Deterministic Puzzle, Daily Challenge, and Endless state machine, remaining-color queue filtering, seeded Rainbow/Bomb spawning, 5-combo Fireball charge ring & piercing path, pre-drop `lightningVisualYs`, live 3-star efficiency projection, and ceiling/miss pressure tracking.
- **`Sources/WhiskersAudioDSP/` (Pure C11 real-time-safe procedural SFX + ambient pad):**
  - `WhiskersAudioDSP.h` / `WhiskersAudioDSP.c` / `module.modulemap` — Preallocated 24-voice procedural synthesizer (with round-robin steal cursor) with lock-free 64-slot `_Atomic` SPSC event ring, lock-free `_Atomic` world-tuned whisper-soft Ambient Pad, explicit denormal flushing, soft-knee headroom ceiling (`< 0.92` linear), and 14 synthesized sound effects. Zero bundled audio files; zero callback allocations or locks.
- **`Sources/WhiskersAndWings/` (Shared SwiftUI App):**
  - `ArtAssets.swift` — `@MainActor`-cached asset loader for bundled *Wingspan*-inspired PNG illustrations in `Resources/Art/`, with graceful fallback to built-in Canvas artwork.
  - `WingspanArtwork.swift` — Live-animated *Wingspan*-style SwiftUI Canvas companions (`Rusty`, `Mochi`, `Pip`), botanical habitat backdrops, and `CompanionPortraitView`.
  - `BubblePalette.swift` — Archival botanical world palettes (Light & Dark), glossy specular spheres, Ice/Lightning/Chameleon/Fireball/Stone/Rainbow/Bomb rendering, Increase Contrast outlines, and colorblind-safe geometric symbols (`Subtle` / `High Contrast` / `Off`).
  - `AppState.swift` — `@MainActor` state & `UserDefaults` persistence, frame-clamped simulation, companion moods, VoiceOver announcements, throttled bucket audio/haptics, pop bursts, falling-drop physics, floating callouts, and victory confetti rain.
  - `BubbleCanvasView.swift` — `Canvas` + `TimelineView` playfield with hoisted interactive overlays (Companion/Fireball/Swap), 44×44pt hit targets, automatic `accessibilityDifferentiateWithoutColor` + `accessibilityReduceMotion` + `colorSchemeContrast` adaptation, and VoiceOver `accessibilityAdjustableAction` aiming.
  - `FieldGuideView.swift` — Collectible naturalist specimen Field Guide displaying all 30 verified Red Panda, Cat, and Bird facts grouped by sanctuary world.
  - `HomeView.swift`, `WorldSelectView.swift`, `SettingsView.swift`, `GameScreenView.swift`, `ContentView.swift`, `WhiskersAndWingsApp.swift` — Full navigation, companion medallions, Stage Clear Field Note unlock cards, Apple Accessibility status dashboard, modal focus/VoiceOver isolation, macOS keyboard controls (including `Shift+←`/`→` fine aim), lifecycle-safe audio pause/resume, and `--screenshot <file.png>` headless capture.
  - `SoundEffectsEngine.swift` & `HapticsController.swift` — `nonisolated` `AVAudioSourceNode` builder capturing ONLY the opaque C synth pointer, route/interruption recovery, background pause/resume, and pre-allocated reusable iOS feedback generators.
- **`Resources/` & `Assets.xcassets/`:**
  - `Resources/Art/{companion-rusty,companion-mochi,companion-pip,backdrop-red-panda-grove,backdrop-sunlit-cat-loft,backdrop-songbird-canopy}.png`
  - `Resources/AppIcon.icns` (macOS) & `Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png` (iOS/iPadOS).

## Build, Signing & Environment Hygiene
- Single flat Git root; local-only embedded-Dolt Beads (`/.beads/` gitignored, `export.auto: false`, `export.git-add: false`, zero tracked `.beads/*` files).
- External build root `~/Library/Developer/Projects/WhiskersAndWings/` for all macOS `.app` bundles, SwiftPM intermediates, test scratch, Clang/SwiftPM caches, and Xcode iOS derived data.
- Declarative `generate_project.py` produces `WhiskersAndWings.xcodeproj` deterministically (gitignored), bundling `Resources/Art/*.png` and `Assets.xcassets`.
- Fail-closed `Tests/check_signing.py` enforces `codesign --verify --strict` and rejects stray `com.apple.FinderInfo` / `com.apple.ResourceFork` extended attributes.

## Phase Status
- **Phase 0–3 (Bootstrap, Core v1, 11×23 Expansion):** Complete & committed on `main`.
- **Phase 4–5 (`bubble-a4t`, `bubble-d72`, `bubble-j6x`, `bubble-p52` — v2 Gameplay Depth + v3 *Whiskers & Wings* Animal Worlds, Field Guide, *Wingspan* Art & Apple Accessibility):** Implemented; running full offline verification gates and final independent cold review.

## Explicit Verification Limits
- **Verified offline:** Core rules, hex parity, all 30 stage anchor invariants, 30 animal facts & unlock/migration rules, Daily streak edge cases, persistence fallback, procedural DSP determinism/headroom/ASan+UBSan sanitizers, external build paths, strict macOS ad-hoc signing, iOS Simulator compile, and 9 offscreen macOS Vision OCR snapshots (Light/Dark/iPad/Field Guide/Accessibility `.accessibility3`).
- **Not yet verified (requires interactive / physical-device check):** Subjective aiming feel and game balance across all 30 stages, live speaker/headphone audio & Ambient Sanctuary Pad auditioning, real-time Instruments audio-thread profiling, physical iOS haptics and device signing/deployment (`run-device.sh`), and live VoiceOver / Switch Control navigation on macOS & iOS.
