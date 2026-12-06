# Whiskers & Wings — Platform-Independent Implementation Contract

Version 4 (Whiskers & Wings: Botanical Glass Craft, 18 Collectible Sanctuary Companions, 84 Naturalist Facts, Varied Objectives & Apple Accessibility). MUST means required.

## 1. Modes, Worlds, Sanctuary & Field Guide
1. **Curated Puzzle Mode (30 Stages across 3 Animal Sanctuary Worlds):**
   - World 1 — *Red Panda Grove* (Stages 1–10, founding companion **Rusty**, *Ailurus fulgens*): 3–4 colors, direct matches, bank shots, hanging drops, Firefly Lantern rescues, calm Zen shot-limit puzzle.
   - World 2 — *Sunlit Cat Loft* (Stages 11–20, founding companion **Mochi**, *Felis catus*): 5–6 colors, Stone blockers, Frosted Ice, Lightning rows, Rainbow & Bomb launcher bubbles, Lantern rescues, Zen puzzle.
   - World 3 — *Songbird Canopy* (Stages 21–30, founding companion **Pip**, *Passeriformes*): 6 colors, Stone vaults, Ice, Lightning, Chameleon tiles, tight bank corridors, faster ceiling countdowns, Lantern rescues, Zen puzzle.
   - **Varied Stage Objectives:** Stages use one of three deterministic win rules:
     - *Clear Board (`.clearAll`):* Clear every bubble on the board.
     - *Firefly Lantern Rescue (`.rescueLanterns`):* Pop or drop every golden lantern-marked bubble (guaranteed occupied & non-stone) to win immediately.
     - *Calm Zen Shot Budget (`.shotLimit`):* No descending ceiling; clear the board within `maxShots`.
   - Unlock Stage `N+1` upon clearing Stage `N`; provide a Settings toggle (`Unlock All Stages`) for free access to all 30 stages, 18 sanctuary visitors, and 84 naturalist facts.
2. **Collectible Sanctuary & Naturalist Field Guide (18 Wildlife Visitors · 84 Verified Facts):**
   - **18 Collectible Sanctuary Animals (6 per world)** welcomed via deterministic gameplay goals across Puzzle, Daily, and Endless modes (avalanche drops, wall bank shots, 3-star clears, ice thawing, lightning chains, center-basket catches, Fireball launches, Daily streaks, Endless milestones).
   - Every unlocked animal appears in the interactive **My Sanctuary** 3-habitat diorama, can be auditioned with a procedural real-time-safe species call, and can be set as the active launcher companion with an optional subtle deterministic trait (`CompanionTrait`, toggleable via `companionPerksEnabled` for pure Classic rules).
   - **84 Verified Naturalist Facts:** 30 stage-linked Field Notes (`AnimalFactCatalog`, 10 per world) plus 54 joyful, funny, uplifting species notes (`SanctuaryCatalog`, 3 per animal covering quirky behavior, perception, courtship, family/gender roles, and human evolutionary ties).
3. **Daily Seeded Challenge:** Deterministic offline challenge derived from local Gregorian calendar date (`YYYY-MM-DD`, FNV-1a 64-bit seed), generating a symmetrical 11-row ceiling-anchored 11×23 board daily while tracking local best scores, active consecutive-day streaks (guarding against stale/out-of-order dates), and a daily featured animal fact.
4. **Endless Arcade Mode:** Seeded via `DeterministicRNG`, starting 11 rows deep and generating valid ceiling-anchored top rows continuously while tracking score, combo, popped/dropped counts, and best score. Allow replaying the current seed or rolling a new seed.

## 2. Hex Grid, Pressure & Bubble Rules
5. **11-Column × 23-Row Tall Alternating Hex Grid:** Rows alternate between `11` columns (even parity, unshifted) and `10` columns (odd parity, shifted right by `+0.5` bubble diameter / `+1.0` radius), with `23` playable rows down (`dangerRow = 23`). Puzzle stages start `10–12` rows deep (and Endless starts `11` rows deep), leaving `11–13` open rows of firing/bouncing space above the danger line. Vertical row spacing MUST equal `sqrt(3) * radius` (exact hex packing).
6. **Board Pressure:**
   - *Puzzle & Daily Modes (`.clearAll` / `.rescueLanterns`):* A solid world-themed ceiling lintel descends 1 row after every `N` settled shots (per-stage `shotsPerCeilingDrop`, +1 on initial cycle when `extraCeilingShot` trait is active).
   - *Shot-Limit Zen Stages (`.shotLimit`):* Ceiling never descends; losing occurs only if `shotsFired >= maxShots` before clearing or a bubble reaches `dangerRow`.
   - *Endless Mode:* After every `N` consecutive **non-popping** shots (miss counter), a new filled top row is inserted at row 0 while existing rows shift down by 1 and grid parity flips so existing bubbles do not jump horizontally.
   - *Loss Condition:* After settling, popping, dropping, and applying any ceiling/row advance, if any remaining bubble's visual row reaches or exceeds `dangerRow` (or shot budget is exhausted on `.shotLimit` stages), the game transitions to `.lost`.
7. **Launcher Queue & Spawning:** Show Current and Next bubble (plus a 3rd `upcomingBubble` preview when the `doublePeek` companion trait is active); allow swapping anytime while ready to fire (disabled while holding a loaded Fireball or during flight). Newly spawned regular bubbles MUST only choose from colors currently present on the board (if only Stone blockers remain, fall back to the stage's palette). Rainbow and Bomb launcher bubbles spawn deterministically at low probability when enabled for the stage/mode.
8. **Bubble Types & Resolution Order:**
   - **Classic Botanical Sea-Glass Colors (6):** Ruby (Blossom), Sapphire (Dewdrop), Emerald (Bamboo Leaf), Amber (Sunburst), Amethyst (Honeycomb), Coral (Pawprint). Matching `>= 3` connected bubbles of the same color pops the cluster.
   - **Iron/Stone Blocker:** Placed in Puzzle/Daily stages; never pops from color matching; removed only when detached from the ceiling, blasted by a Bomb, zapped by Lightning, or pierced by Fireball.
   - **Frosted Ice (`.ice(color)`):** Introduced in World 2 (Stages 14–20) and World 3; cannot color-match while frozen; adjacent pops crack the frost into `.color(color)` (Bomb, Lightning, Fireball, and detachment destroy it directly).
   - **Lightning (`.lightning`):** Introduced in World 2 (Stages 16–20) and World 3; triggered by direct shot contact, an adjacent pop, a Bomb blast, or a pierced/adjacent Fireball trail, clearing the entire logical row (including Stone & Ice) and cascading into any Lightning tiles adjacent to cleared cells on neighboring rows (`r±1`).
   - **Chameleon (`.chameleon(a, b)`):** Introduced in World 3 (Stages 23–30); matches its active color `a` and alternates to `b` after every settled shot.
   - **Combo-Charged Piercing Fireball (`.fireball`):** 5 consecutive popping shots (4 with `fasterFireball` trait) fill the launcher charge ring; activating Fireball (`Fireball` button or `F` key) loads a piercing shot that burns straight through bubbles (including Stone & Ice) to the ceiling, slicing overhangs loose.
   - **Floor Foraging Baskets:** 5 woven floor baskets (`50 · 100 · 250 · 100 · 50`, +25% on center 250 basket with `wideCenterBucket` trait) catch falling detached bubbles and award deterministic bucket points based on column landing index.
   - **Rainbow (Wildcard):** Snaps like a regular bubble and connects across any adjacent color cluster(s). If any adjacent color cluster reaches `>= 3` bubbles including the Rainbow (and any other adjacent Rainbows), every qualifying cluster + the Rainbow(s) pop.
   - **Bomb (1-Ring Blast):** On snap, detonates immediately, removing itself and every occupied 1-ring hex neighbor (including Stone blockers).
   - **Ceiling-Anchor Detachment:** Immediately after pops, Lightning, Fireball, or Bomb blasts, perform BFS from all remaining bubbles in logical row `0` (anchored to the ceiling). Any bubble unreachable from row `0` detaches and drops into the floor foraging baskets for bonus points.

## 3. Ballistics, Aiming & Scoring
9. **Continuous Ballistics, 1-Bounce Guide & Landing/Cluster Preview:** Compute exact wall reflections against left/right board walls (`x = radius` and `x = boardWidth - radius`) and collision against the ceiling (`y = ceilingY + radius`) or existing bubbles (center distance `<= collisionDiameter`). Aim angles clamp safely away from horizontal (`[10°, 170°]`). The live trajectory guide MUST trace up to **1 wall bounce**, predict the exact empty landing hex cell (`predictedSnapCoord`), and highlight any `>= 3` matching cluster (`predictedMatchCoords`) without mutating live grid state.
10. **Snap Integrity:** On collision, snap to the nearest valid unoccupied hex cell within the grid; never overwrite an occupied cell or snap outside valid column bounds for that row's parity.
11. **Scoring, Bank-Shot Bonus & Stars:**
    - Base pop score: `10` points per popped bubble (multiplied by active consecutive-pop combo multiplier `1 + min(combo - 1, 5) * 0.5` rounded to integer).
    - **Bank-Shot Bonus:** Popping after reflecting off a side wall awards `+50%` bonus on pop score (`+75%` with `bankShotMastery` trait) and increments bank-shot stats.
    - Exponential floating-drop bonus: `20 * min(2^(dropped - 1), 1024)` (+15% with `avalancheBonus` trait) plus deterministic floor basket bonuses.
    - Puzzle star rating (1–3 stars) based on stage shots vs. par efficiency thresholds; persist best score & highest star count per stage.

## 4. Visuals, Apple Accessibility, Controls & Audio
12. **Controls & Tabletop Layout:**
    - Touch (iOS/iPadOS): Drag on playfield to aim, release to fire, drag below cannon line to cancel; tap Next bubble / Swap button to swap; tap companion beside the launcher to hear their species call.
    - macOS: Mouse drag/click to aim & fire, plus full keyboard controls (`←`/`→` aim, `Shift+←`/`→` 1° fine aim, `↑`/`Return` fire or advance after Stage Clear, `Space` swap, `Tab` focus navigation, `F` Fireball, `P`/`Esc` pause, `R` restart).
    - Adaptive wide-screen tabletop side wings (`width >= 760pt` on Mac & landscape iPad) display companion details, live Sanctuary Quest tracker, stage goal, and keyboard legend without crowding the 11×23 playfield.
13. **Naturalist Watercolor Art & Apple Accessibility:**
    - 18 bundled watercolor & colored-pencil wildlife specimen portraits, 3 botanical habitat backdrops, and App Icon (`Resources/Art/` + `Resources/AppIcon.icns` + `Assets.xcassets/AppIcon.appiconset/`), paired with botanical sea-glass bubbles, world-themed ceilings, bouncing foraging baskets, hex-neighbor snap ripples, and first-encounter mechanic tips.
    - VoiceOver playfield summary, `accessibilityAdjustableAction` aiming, custom actions (Fire/Swap/Fireball), and live `AccessibilityNotification.Announcement` callouts.
    - Automatic system accessibility adaptation: `accessibilityReduceMotion`, `accessibilityDifferentiateWithoutColor` (auto-upgrades botanical bubble emblems to High Contrast), `colorSchemeContrast == .increased`, Dynamic Type up to `.accessibility3`, 44×44pt minimum hit targets, and modal focus/accessibility isolation.
14. **Real-Time-Safe Procedural Audio & Haptics:** Synthesize all 15 SFX (including species-varied procedural `BUBBLE_SFX_ANIMAL_CALL` vocalizations, basket glass-clinks, Fireball, Ice crack, Lightning zap, and harmonic combo chord swells) plus an optional whisper-soft world-tuned procedural Ambient Pad in C (`Sources/WhiskersAudioDSP`) via `AVAudioEngine` / `AVAudioSourceNode` with zero bundled audio files, lock-free atomic SPSC event ring + atomic ambient state, zero callback allocations/locks/ObjC calls, denormal flushing, soft-knee clipping headroom (< 0.92), route/interruption recovery, and background/window-close teardown. Automated offline tests MUST remain strictly silent.
15. **Persistence & Safety:** Store progress (`whiskers.progress.v1`, including `PlayerStats`, unlocked sanctuary animals, active companion, and seen mechanic tips) and settings (`whiskers.settings.v1`, including `companionPerksEnabled`) in `UserDefaults`. Corrupt, truncated, or older-schema JSON MUST decode cleanly with safe defaults without crashing.

## 5. Build, Signing & Verification Invariants
16. External build root `~/Library/Developer/Projects/WhiskersAndWings/`; fail-closed `Tests/check_signing.py`; deterministic `generate_project.py`; silent offline tests (`bash test.sh`), macOS release build (`bash build.sh`), iOS Simulator compile (`bash run-simulator.sh --build-only`), and offscreen Vision OCR snapshots (`Tests/ProductUI.swift`). Physical device feel, VoiceOver auditioning, and live audio listening remain separate manual verification.
