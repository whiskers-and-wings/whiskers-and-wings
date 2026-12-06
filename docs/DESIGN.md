# Whiskers & Wings — Design & Implementation Status

## Architecture Overview

**Whiskers & Wings** is a native, offline, dependency-free Swift / SwiftUI classic Bubble Shooter for macOS 14+ and iOS/iPadOS 17+ (universal iPhone + iPad), set across three *Wingspan*-inspired watercolor animal sanctuary worlds featuring **18 collectible wildlife companions**, an interactive **My Sanctuary** diorama, an **84-fact naturalist Field Guide** (30 stage field notes + 54 joyful, funny species facts), varied puzzle objectives (Board Clear, Firefly Lantern Rescue, Calm Zen Shot-Limit), tactile botanical sea-glass visuals, and comprehensive Apple Accessibility support.

### Modules
- **`Sources/WhiskersCore/` (Pure Swift, zero UI/AVFoundation imports):**
  - `DeterministicRNG.swift` — SplitMix64 seeding + Xoshiro256++ PRNG for bit-exact replays, seeded Endless runs, and unit tests.
  - `BubbleTypes.swift` — Data models (`BubbleColor`, `BubbleKind`, `HexCoord`, `GameMode`, `WorldTheme`, `CompanionMood`, `StageObjective`, `MechanicTip`, `StageDefinition`, `AimGuide` with `predictedSnapCoord`/`predictedMatchCoords`, `ShotResolution` with `bankShotMatch`/`bankShotBonus`, `PlayerStats`, `PlayerProgress`, `GamePreferences`).
  - `SanctuaryCatalog.swift` — 18 collectible wildlife companions (6 per world) with skill/playstyle `UnlockGoal` criteria, optional deterministic `CompanionTrait` perks, habitat/size/diet metadata, and 54 joyful/funny verified naturalist facts.
  - `AnimalFacts.swift` — `AnimalFact` & `AnimalFactCatalog`: 30 verified stage-linked naturalist field notes (10 Red Panda, 10 Cat, 10 Bird) with scientific binomials and deterministic `dailyFact(forDateKey:)`.
  - `HexGrid.swift` — Tall 11-column × 23-row alternating hex grid (`11`/`10`, `dangerRow = 23`), parity-preserving Endless top-row push (`parityOffset ^= 1`), nearest-supported empty-cell snapping, match-3+ flood fill with Rainbow wildcard bridging, Ice cracking, Lightning row clearing + chaining, Chameleon color cycling, Bomb 1-ring blast, ceiling-anchor BFS detachment, and 5 floor scoring baskets.
  - `Ballistics.swift` — Sub-stepped continuous projectile motion, persistent `bouncedDuringFlight` tracking, piercing Fireball motion, exact wall reflections, forgiving `0.88 * diameter` corridor collision, pull-down cancel guard, and 1-wall-bounce aim guide raycast with non-mutating predicted snap & cluster match calculation.
  - `StageCatalog.swift` — 30 curated, ceiling-anchored Puzzle stages sculpted 10–12 rows deep × 11/10 columns across *Red Panda Grove*, *Sunlit Cat Loft*, and *Songbird Canopy*, alternating between Classic Board Clear (18 stages), Firefly Lantern Rescue (9 stages), and Calm Zen Shot-Limit (3 stages).
  - `DailyChallenge.swift` — Offline deterministic Gregorian `YYYY-MM-DD` daily 11×23 stage generator and consecutive-day streak helper.
  - `GameEngine.swift` — Deterministic Puzzle, Daily Challenge, and Endless state machine, remaining-color 3-bubble queue (`currentBubble`, `nextBubble`, `upcomingBubble`), bank-shot detection & bonus, optional `CompanionTrait` modifiers, Rescue/Zen objective resolution, combo-charged Fireball, and live 3-star efficiency projection.
- **`Sources/WhiskersAudioDSP/` (Pure C11 real-time-safe procedural SFX + ambient pad):**
  - `WhiskersAudioDSP.h` / `WhiskersAudioDSP.c` / `module.modulemap` — Preallocated 24-voice procedural synthesizer with lock-free 64-slot `_Atomic` SPSC event ring, lock-free `_Atomic` world-tuned whisper-soft Ambient Pad, explicit denormal flushing, soft-knee headroom ceiling (`< 0.92` linear), and 15 synthesized sound effects including species-varied `BUBBLE_SFX_ANIMAL_CALL`. Zero bundled audio files; zero callback allocations or locks.
- **`Sources/WhiskersAndWings/` (Shared SwiftUI App):**
  - `ArtAssets.swift` — `@MainActor`-cached asset loader for bundled watercolor PNG portraits & backdrops in `Resources/Art/`, with graceful fallback to built-in Canvas artwork.
  - `WingspanArtwork.swift` — Live-animated *Wingspan*-style SwiftUI Canvas companions, botanical habitat backdrops, `CompanionPortraitView`, and `AnimalPortraitView` (for all 18 collectible species with locked silhouettes).
  - `BubblePalette.swift` — Archival botanical world palettes (Light & Dark), luminous sea-glass jewel spheres, bespoke naturalist colorblind emblems (Blossom, Dewdrop, Bamboo Leaf, Sunburst, Honeycomb, Pawprint), and special tile renderers.
  - `AppState.swift` — `@MainActor` state & `UserDefaults` persistence, frame-clamped simulation, lifetime `PlayerStats` & live Sanctuary unlock evaluation + toast alerts, first-encounter `MechanicTip` tracking, hex-neighbor snap ripples, staggered avalanche drop cascades, botanical pop bursts, and victory confetti rain.
  - `BubbleCanvasView.swift` — `Canvas` + `TimelineView` playfield with world-themed ceiling lintels, bouncing foraging floor baskets, aim ghost landing cell + matching cluster glow, firefly lantern halos, permanent expressive companion + dedicated Fireball slot + 2-bubble `doublePeek` slot, and full Apple Accessibility.
  - `SanctuaryView.swift` — Interactive 3-habitat **My Sanctuary** diorama with perched visitor medallions, unlock progress rings, and illustrated *Wingspan* specimen detail sheets with Hear Call & Bring Along actions.
  - `FieldGuideView.swift` — Upgraded Field Guide switching between **Stage Notes** (30 facts) and **Species Cards** (18 animals · 54 facts).
  - `HomeView.swift` — Redesigned Sanctuary Home with illustrated habitat hero card, daily Field Whisper, Continue Stage CTA, 2-up Daily/Endless cards, and bottom navigation dock.
  - `GameScreenView.swift` — Adaptive layout featuring wide-screen Mac/iPad tabletop side wings (companion card, live Sanctuary Quest tracker, stage goal, controls), first-encounter mechanic tip banners, Sanctuary Visitor unlock toasts, and Return-to-advance victory flow.
  - `WorldSelectView.swift`, `SettingsView.swift`, `ContentView.swift`, `WhiskersAndWingsApp.swift`, `SoundEffectsEngine.swift`, `HapticsController.swift`.
- **`Resources/`, `Assets.xcassets/`, & `docs/MARKETING.md`:**
  - 18 bundled watercolor wildlife specimen portraits (`Resources/Art/companion-*.png`), 3 botanical world backdrops (`Resources/Art/backdrop-*.png`), App Icon (`Resources/AppIcon.icns` & `Assets.xcassets`), and ready-to-publish website + App Store Connect copy (`docs/MARKETING.md`).

## Build, Signing & Environment Hygiene
- Single flat Git root; local-only embedded-Dolt Beads (`/.beads/` gitignored, `export.auto: false`, `export.git-add: false`, zero tracked `.beads/*` files).
- External build root `~/Library/Developer/Projects/WhiskersAndWings/` for all macOS `.app` bundles, SwiftPM intermediates, test scratch, Clang/SwiftPM caches, and Xcode iOS derived data.
- Declarative `generate_project.py` produces `WhiskersAndWings.xcodeproj` deterministically (gitignored), bundling all 21 `Resources/Art/*.png` illustrations and `Assets.xcassets`.
- Fail-closed `Tests/check_signing.py` enforces `codesign --verify --strict` and rejects stray `com.apple.FinderInfo` / `com.apple.ResourceFork` extended attributes.

## Phase Status
- **Phases 0–5 (Bootstrap, Core v1, 11×23 Expansion, v2 Depth, v3 Worlds/Field Guide/Accessibility):** Complete & committed on `main`.
- **Stage 1 (`bubble-2ft` — Feel, Juice & Botanical Craft):** Complete & verified offline.
- **Stage 2 (`bubble-xh3` — 18 Collectible Sanctuary Animals, Unlock Goals, 54 Joyful Facts, Watercolor Portraits & My Sanctuary):** Complete & verified offline.
- **Stage 3 (`bubble-hit` — Firefly Lantern Rescues, Zen Shot-Limit Stages, Redesigned Sanctuary Home, Tabletop Wide-Screen UX & First-Encounter Tips):** Complete, cold-reviewed, and verified offline.
- **Parallel Marketing (`docs/MARKETING.md`):** Complete.

## Explicit Verification Limits
- **Verified offline:** Core rules, hex parity, all 30 stage anchor & rescue-target invariants, aim prediction, bank-shot bonuses, 18 sanctuary animals & unlock criteria, 84 animal facts, companion traits, Rescue/Zen objectives, persistence & legacy save migrations, procedural DSP determinism/headroom/silence across 44.1/48/96 kHz, external build paths, strict macOS ad-hoc signing, iOS Simulator compile, and 11 offscreen macOS Vision OCR snapshots (Home, Sanctuary, Field Guide, Worlds, Light/Dark Gameplay, Lantern Rescue, Wide-Screen iPad Tabletop, Daily, Settings, Large Text `.accessibility3`).
- **Not yet verified (requires interactive / physical-device check):** Subjective aiming feel and difficulty tuning across Rescue/Zen stages, live speaker/headphone audio auditioning (including new species calls), real-time Instruments audio-thread profiling, physical iOS haptics and device signing/deployment (`run-device.sh`), and live VoiceOver / Switch Control navigation on macOS & iOS.
