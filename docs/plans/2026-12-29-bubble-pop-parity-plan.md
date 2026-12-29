# Whiskers & Wings — Bubble Pop! Gameplay, Feel, Audio & Infinite Progression Parity Plan

## Goal
Bring **Whiskers & Wings** to full gameplay, speed/timing, aiming, ball-switching, special-block, powerup, animation, and procedural sound/haptic parity with **Bubble Pop! Puzzle Game Legend / Bubble Pop Origin!** (BitMango / Puzzle1Studio), while preserving the *Wingspan* botanical sea-glass identity, 100% offline zero-ad/zero-IAP privacy posture, and extending the 30-stage campaign into a data-driven seamless infinite campaign (`Stage 31…∞`).

## Scope
- **In scope:** Shot-budget level rules (with optional descending-ceiling mix-in), score-based 3-star thresholds, end-of-level remaining-shots firework finale, 2-bounce marching aim guide (3 bounces for Super Aim), launcher ring shot counter & curved orbit-swap, 12 obstacle/special-block types including 2-ring board Bombs, unified 4-slot bottom Booster Dock with in-level earned Bomb (20 drops) & Beam (7-combo streak) plus offline self-balancing/diversity grants, 32-voice C11 procedural DSP with 28 cues, staggered pop-ripple VFX, iOS haptics, portable versioned `LevelSpec` JSON packs (plus stdlib Python TOML compiler), `LevelValidator`, seamless `InfiniteLevelGenerator` Chapters (`Stage 31…∞`), and one-time non-nagging opt-in curated-pack milestone handling.
- **Out of scope (deferred as follow-ups):** Playable mini-game plug-in for earning offline boosters (`FU-001`), on-device local AI level-pack generator targeting `LevelSpec` (`FU-002`), and optional server-side one-bit curated-pack exhaustion webhook (`FU-003`).

## Empirical Timing & Mechanics Reference (Measured at 20 FPS from Real Gameplay Captures)
Measured directly from 20 FPS video + audio captures of *Bubble Pop! Puzzle Game Legend* (`M-KkT3O1SGU`) and *Bubble Pop Origin!* (`JYEx0yKjQDs`):

| Event / Mechanic | Measured Reference Timing / Behavior | Target Implementation Constant |
|---|---|---|
| **Direct shot flight (~11 rows)** | `250ms` (`~44–48 rows/s`, tapered white comet motion trail) | Keep `Ballistics.launchSpeed = 82.0` (`~230–270ms`), add tapered motion-streak comet trail (`~5` segments / stroked polyline fading behind projectile) |
| **1-bounce bank shot flight** | `450ms` total (`250ms` to wall + `200ms` after bounce); brief reflection elbow persists `~80ms` | Analytic swept-circle reflection at `launchSpeed = 82.0` + wall-bounce spark & `80ms` trail bend fade |
| **Aiming bounces & line** | **2 wall bounces (`maxBounces = 2`) by default**, color-tinted marching dotted line, wall bounce vertex ring, predicted landing ghost + cluster highlight | `Ballistics.computeAimGuide(..., maxBounces: 2)` default (3 bounces when Super Aim active); animated forward-marching dots |
| **Launcher orbit-swap** | `180–200ms` smooth 180° circular arc swap around launcher center; shot counter centered inside ring; Next bubble sits at ~4:30 o'clock on ring | Tap within `1.9 * bubbleRadius` of `launcherOrigin` (without upward drag) swaps Current ↔ Next with `0.18s` opposing circular arc animation; prevents stray accidental tap-shots near launcher |
| **Next-bubble reload after fire** | `150ms` glide from 4:30 → 12:00 + `120ms` scale-in of new Next bubble; shot counter decrements immediately on fire | `0.15s` reload slide animation + `0.14s` launcher downward kickback (`4pt`) & spring settle |
| **Pop swell + ripple wave** | Each popped bubble swells `1.0x → 1.30x` for `~85ms` before bursting into a `180ms` colored ring + score popup; **outward BFS wave stagger = `45ms` per hop** from impact coord, synced to ascending `"bloop-bloop"` audio | Visual `PoppingBubbleEffect` layer in `AppState` (engine stays deterministic and immediately ready) with `delay = hopDistance * 0.045`, `swellDuration = 0.085`, `ringDuration = 0.22` |
| **Detached cluster drop** | `~90ms` upward/outward scatter lift (`vy ≈ -6.5`), `~600ms` snappy gravity drop to floor baskets, soft bounce + energy streaks flying directly into Slot 1 (Bomb) charge meter | Keep immediate bottom-to-top drop release (`0.018s`/row rank), add energy streaks flying into Slot 1 Bomb meter when bubbles drop |
| **2-ring snap ripple** | Impacted cluster compresses and rebounds cleanly | 1-ring (`0.22 * r`) + delayed 2-ring (`0.09 * r`, `0.04s` lag) damped hex spring wave |
| **Bomb blast & aim preview** | Preview draws **exact 2-ring hex lattice outline** around landing cell + white highlight rims on all targeted bubbles; explosion = `100ms` white-gold flash + `350ms` blast cloud + `150ms` yellow target rings | `HexGrid.bombBlastCoords(around:radius: 2)` + 2-ring lattice preview in `BubbleCanvasView` + multi-stage explosion FX |
| **Beam Shot & aim preview** | Straight glowing cyan-green dotted ray with white rims on hit bubbles; fire = `100ms` extension sweep + `250ms` core hold + `550ms` taper fade (`900ms` total; playable again after `~350ms`) | Upgrade `ColumnBeamEffect` to animated sweep-in (`0.10s`) → bright hold (`0.25s`) → smooth taper fade (`0.55s`) |
| **Bottom 4-slot Booster Dock** | Unified 4-slot dock directly below launcher ring: **Slot 1 Bomb** (orange liquid fill charges at **20 dropped bubbles**, cumulative, never resets on miss), **Slot 2 Rainbow**, **Slot 3 Row Lightning**, **Slot 4 Beam Shot** (charges at **7 consecutive popping shots**, `Combo x2…x7` badge above slot; Super Beam upgrade on 3+ win streak). Dock slides down cleanly (`160ms`) while a booster is armed, exposing a prominent Cancel button. | Single unified 4-slot dock keeping compact iPhone targets `>=44×44pt` |
| **Combo scoring & praise tiers** | Consecutive pop combos multiply per-bubble score (`10 * combo`, capped at `70`) and drop score (`20 * combo`); praise callouts escalate: `NICE!` → `COOL!` → `GOOD!` → `GREAT!` → `AWESOME!` → `AMAZING!`; crossing 1★/2★/3★ launches a golden star arcing (`0.65s`) up into the top score-to-stars progress bar | Score-based 3-star progress bar (`starThresholds: [Int]`), flying `StarUnlockEffect` up into top HUD bar, escalating praise tiers |
| **Tall level opening pan** | Tall boards pan smoothly from top to starting bottom rows over `~1.1–1.4s`, then flash a `~0.75s` objective pill (`"Clear all bubbles!"` / `"Free 3 lanterns!"` / `"Clear the crown!"`) | Skippable immediately on any touch/drag/key and skipped under `accessibilityReduceMotion` |
| **End-of-level Win Finale** | `"STAGE CLEAR!"` punch-in, then every remaining launcher shot launches upward at `~105ms`/bubble (`~80ms` if >20 shots, tap anywhere to fast-forward, instant under Reduce Motion) in playful firework arcs bursting for `+500` each (plus deterministic basket bonus tally), filling the 3-star bar, followed `~650ms` later by sequential `260ms`-per-star Win Card reveal | Deterministic `remainingShotBonus` + `finaleShotCount` computed in `GameEngine`, animated in `AppState`/`BubbleCanvasView` before presenting Win overlay |

## Design & Architecture Decisions
1. **Board Pressure:** Switch Puzzle, Infinite Chapters, and Daily Challenge to **shot budgets** (`shotBudget: Int` on `StageDefinition`). Retain optional `ceilingDropInterval: Int? = nil` so select challenge stages can still mix in descending ceilings. Keep Endless Arcade's miss-based row-push survival untouched. Update `CompanionTrait.extraCeilingShot` (*Steady Perch*) to grant **`+2 Bonus Shots`** at stage start (and `+1` first ceiling cycle when `ceilingDropInterval` is non-nil).
2. **Offline Boosters (Zero Ads / Zero IAP):**
   - **In-level earned:** `20` dropped bubbles → free Bomb charge in Slot 1 (`15` with `avalancheBonus` companion perk); `7` consecutive popping shots → free Beam Shot charge in Slot 4 (`5` with `fasterFireball` companion perk); `3+` consecutive stage wins → radiant Super Beam upgrade in Slot 4 at stage start.
   - **Offline tray inventory (`BoosterInventory`):** Starter kit (`3` of each of the 4 boosters) replenished via `BoosterGrantReason`:
     - *Self-balancing assist (`Companion Care Package`):* Track `consecutiveFailuresByStage: [Int: Int]` in `PlayerProgress`. After 2 consecutive losses on a stage, offer a free Bomb/Rainbow or `+3` bonus shots before retrying; after 4+ losses, offer a free Column Beam + `+5` bonus shots (toggleable via `adaptiveAssistsEnabled` in `GamePreferences`, default `true`, reset on win).
     - *Diversity & skill milestones:* 3★ stage clear (`+1` rotating booster), Daily Challenge clear (`+1` Rainbow + `+1` Bomb), first win with a new Sanctuary Companion (`+1` Explorer Gift), every 5th Infinite Chapter stage (`+1` of two boosters).
     - *Future seam:* Extensible `BoosterGrantReason.miniGameReward` case for future mini-game / story integration.
3. **Zero-Dependency Portable Level Spec:** Versioned JSON (`schemaVersion: 1`, ASCII hex rows) bundled in both `Package.swift` and `generate_project.py`. Includes stdlib-only Python script `Tools/compile_level_pack.py` (Python 3.11+ `tomllib`) to compile/validate TOML packs into JSON packs independently of app builds.
4. **One-Time, Non-Nagging Opt-In Handcrafted-Pack Milestone Ask:** Keep `PrivacyInfo.xcprivacy` 100% zero-background-telemetry (`Data Not Collected`). When a player finishes the last handcrafted stage (Stage 30) and crosses into Infinite Chapters (`Stage 31+`), show a **single one-time** non-nagging milestone choice persisted in `GamePreferences.packMilestoneChoice: PackMilestoneChoice` (`unasked`, `alwaysAskOnPackEnd`, `neverAsk`):
   - Buttons: **Notify Once** (opens user-initiated share/mailto containing only pack ID `curated-v1`, zero device/user identifiers, and sets preference to `neverAsk`), **Always** (performs user-initiated action and remembers choice for future pack milestones without re-asking), **No Thanks** (sets `neverAsk` permanently; editable in Settings). Zero background network calls ever.
5. **Save Compatibility:** Every new field in `PlayerProgress`, `SavedRunSnapshot`, and `GamePreferences` decodes leniently (`decodeIfPresent` with safe defaults) so v0.4.0 saves migrate losslessly.

## Milestones
### Step 0 — Plan Gate, Follow-Ups & Commit
- Write this plan to `docs/plans/2026-12-29-bubble-pop-parity-plan.md`, run `agent-kit plan-gate check`, log `FU-001..FU-003` via `agent-kit followup add`, and commit plan to `main`.

### Milestone 1 — Shot Budgets, Score Stars, 2-Bounce Aiming, Launcher Orbit-Swap & Win Finale
- Edit `Sources/WhiskersCore/BubbleTypes.swift`, `Sources/WhiskersCore/Ballistics.swift`, `Sources/WhiskersCore/GameEngine.swift`, `Sources/WhiskersCore/SanctuaryCatalog.swift`, `Sources/WhiskersCore/StageCatalog.swift`, `Sources/WhiskersCore/DailyChallenge.swift`, `Sources/WhiskersAndWings/AppState.swift`, `Sources/WhiskersAndWings/BubbleCanvasView.swift`, `Sources/WhiskersAndWings/GameScreenView.swift`.
- Add TDD suite `Tests/WhiskersCoreTests/BubblePopCoreRulesTests.swift`.

### Milestone 2 — Special Blocks / Obstacles Parity (All 12 Types)
- Edit `Sources/WhiskersCore/BubbleTypes.swift`, `Sources/WhiskersCore/HexGrid.swift`, `Sources/WhiskersCore/GameEngine.swift`, `Sources/WhiskersCore/Ballistics.swift`, `Sources/WhiskersAndWings/BubblePalette.swift`, `Sources/WhiskersAndWings/BubbleCanvasView.swift`, `Sources/WhiskersAndWings/AppState.swift`, `Sources/WhiskersAndWings/WorldSelectView.swift`.
- Add `.wood(hits:)`, `.cloud`, `.blackHole(active:switches:)`, `.ghost(color:solid:)`, `.duo(outer:inner:)`, `.paint(BubbleColor)`, `.plusMoves(BubbleColor, Int)`, `.minusMoves(BubbleColor, Int)`, on-board `.bomb` with 2-ring hex blast (`radius: 2`), cloud-aware BFS anchoring, deterministic 6-step `settle()`, botanical colorblind art, `MechanicTip`s, and VoiceOver labels.
- Add TDD suite `Tests/WhiskersCoreTests/ObstacleParityTests.swift`.

### Milestone 3 — Unified 4-Slot Booster Dock, In-Level Charges & Offline Self-Balancing Boosters
- Edit `Sources/WhiskersCore/BubbleTypes.swift`, `Sources/WhiskersCore/GameEngine.swift`, `Sources/WhiskersCore/Ballistics.swift`, `Sources/WhiskersAndWings/AppState.swift`, `Sources/WhiskersAndWings/BubbleCanvasView.swift`, `Sources/WhiskersAndWings/GameScreenView.swift`, `Sources/WhiskersAndWings/SettingsView.swift`.
- Implement cumulative 20-drop Bomb charge (`15` with `avalancheBonus`), 7-combo Beam charge (`5` with `fasterFireball`), 3-win-streak Super Beam upgrade, Row Lightning booster, 2-ring Bomb lattice preview, `BoosterInventory`, `BoosterGrantReason`, `Companion Care Package` retry assists (2-loss & 4-loss), and diversity/milestone grants.
- Add TDD suite `Tests/WhiskersCoreTests/BoosterParityTests.swift`.

### Milestone 4 — Empirically Matched Animations, 32-Voice C11 Audio DSP & Haptics
- Edit `Sources/WhiskersAudioDSP/include/WhiskersAudioDSP.h`, `Sources/WhiskersAudioDSP/WhiskersAudioDSP.c`, `Sources/WhiskersAndWings/SoundEffectsEngine.swift`, `Sources/WhiskersAndWings/HapticsController.swift`, `Sources/WhiskersAndWings/AppState.swift`, `Sources/WhiskersAndWings/BubbleCanvasView.swift`.
- Bump to 32 preallocated voices / 128-slot lock-free SPSC ring, 12-step glassy-marimba combo scale, 10 new cues (`18..27`), distance-ordered `45ms`/hop staggered pop waves with `85ms` swell, 2-ring snap ripples, obstacle VFX pools, escalating praise banners, energy streaks to Slot 1, and expanded iOS haptics.
- Extend `Tests/WhiskersCoreTests/AudioDSPTests.swift` across 44.1 / 48 / 96 kHz.

### Milestone 5 — Portable `LevelSpec` Format & Seamless Infinite Campaign (`Stage 31…∞`)
- Create `Sources/WhiskersCore/LevelSpec.swift`, `Sources/WhiskersCore/LevelValidator.swift`, `Sources/WhiskersCore/InfiniteLevelGenerator.swift`, `Resources/Levels/curated_campaign.json`, `Tools/compile_level_pack.py`.
- Edit `Package.swift`, `generate_project.py`, `Sources/WhiskersCore/StageCatalog.swift`, `Sources/WhiskersCore/BubbleTypes.swift`, `Sources/WhiskersAndWings/HomeView.swift`, `Sources/WhiskersAndWings/WorldSelectView.swift`, `Sources/WhiskersAndWings/GameScreenView.swift`, `Sources/WhiskersAndWings/SettingsView.swift`.
- Lift `1...30` cap on `PlayerProgress` stages while keeping `1...30` filter on `AnimalFactCatalog` notes; add Chapter Selector, seamless Stage 30 → 31+ progression, and one-time non-nagging milestone choice.
- Add TDD suite `Tests/WhiskersCoreTests/LevelSpecAndInfiniteTests.swift`; update `Tests/test_generate_project.py` and `Tests/WhiskersCoreTests/PersistenceTests.swift`.

### Milestone 6 — UI Snapshots, Docs, Offline Gates & Independent 3-Lens Review
- Update `docs/REQUIREMENTS.md`, `docs/DESIGN.md`, and `Tests/ProductUI.swift`.
- Run all 4 silent offline gates, run cross-provider `three-lens-review`, fix findings, re-verify, commit atomically, and push `main`.

## Verification
- **Offline gates (silent, safe anytime):**
  - `bash test.sh` — Swift core unit tests + Python build-path / signing / project-generator tests
  - `bash build.sh` — external Mac release build + strict `Tests/check_signing.py` verification
  - `bash run-simulator.sh --build-only` — generated Xcode project iOS Simulator compile check
  - `bash verify-ui.sh` — offscreen macOS `--screenshot` + Vision OCR UI verification
- **Live / physical-device checks (separate evidence; never implied from offline passes):**
  - Side-by-side timing & game-feel testing on iPhone/iPad, live speaker audio auditioning across all 28 SFX cues, physical iOS haptics, and live VoiceOver / Switch Control walkthrough.

## Risks & Re-plan Triggers
- **Compact 6.1" iPhone layout crowding:** Re-plan if the 11×15 board + launcher ring + companion + 4-slot dock cannot preserve `>=44×44pt` targets without shrinking the board excessively.
- **SwiftPM vs. Xcode static-lib resource loading:** Use `#if SWIFT_PACKAGE` `Bundle.module` with `Bundle.main` fallback; re-plan if either toolchain cannot locate `Resources/Levels/curated_campaign.json`.
- **Multi-obstacle chain edge cases:** Re-plan if `Cloud` + `Black Hole` + `Board Bomb` + `Duo` + `Paint` interactions yield nondeterminism or contradictions beyond the 6-step `settle()` order.
- **Legacy save compatibility:** Re-plan if any v0.4.0 `SavedRunSnapshot` or `PlayerProgress` fixture fails lossless decode.
