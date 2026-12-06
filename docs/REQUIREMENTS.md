# Bubble Pop — Platform-Independent Implementation Contract

Version 2 (Approved v1 Specification). MUST means required.

## 1. Modes & Progression
1. **Curated Puzzle Mode:** Provide 30 data-driven stages grouped into 3 themed worlds of 10 stages each:
   - World 1 — *Coastal Glass* (Stages 1–10): 3–4 colors, direct matches, bank shots, hanging drops.
   - World 2 — *Prism Cavern* (Stages 11–20): 5–6 colors, Iron/Stone blockers, Rainbow & Bomb launcher bubbles.
   - World 3 — *Deep Cosmos* (Stages 21–30): 6 colors, Stone vaults, tight bank corridors, faster ceiling countdowns.
   - Clearing every bubble on the board wins the stage. Unlock Stage `N+1` upon clearing Stage `N`; provide a Settings toggle (`Unlock All Stages`) for free stage access.
2. **Endless Arcade Mode:** Seeded via `DeterministicRNG`, generating valid ceiling-anchored top rows continuously while tracking score, combo, popped/dropped counts, and best score. Allow replaying the current seed or rolling a new seed.

## 2. Hex Grid, Pressure & Bubble Rules
3. **11-Column × 23-Row Tall Alternating Hex Grid:** Rows alternate between `11` columns (even parity, unshifted) and `10` columns (odd parity, shifted right by `+0.5` bubble diameter / `+1.0` radius), with `23` playable rows down (`dangerRow = 23`). Puzzle stages start `10–12` rows deep (and Endless starts `11` rows deep), leaving `11–13` open rows of firing/bouncing space above the danger line. Vertical row spacing MUST equal `sqrt(3) * radius` (exact hex packing).
4. **Board Pressure:**
   - *Puzzle Mode:* A solid ceiling descends 1 row after every `N` settled shots (per-stage `shotsPerCeilingDrop`).
   - *Endless Mode:* After every `N` consecutive **non-popping** shots (miss counter), a new filled top row is inserted at row 0 while existing rows shift down by 1 and grid parity flips so existing bubbles do not jump horizontally.
   - *Loss Condition:* After settling, popping, dropping, and applying any ceiling/row advance, if any remaining bubble's visual row reaches or exceeds the bottom danger row (`dangerRow`), the game transitions to `.lost`.
5. **Launcher Queue & Spawning:** Show Current and Next bubble; allow swapping anytime while ready to fire. Newly spawned regular bubbles MUST only choose from colors currently present on the board (if only Stone blockers remain, fall back to the stage's palette). Rainbow and Bomb launcher bubbles spawn deterministically at low probability when enabled for the stage/mode.
6. **Bubble Types & Resolution Order:**
   - **Classic Colors (6):** Red, Blue, Green, Yellow, Purple, Orange. Matching `>= 3` connected bubbles of the same color pops the cluster.
   - **Iron/Stone Blocker:** Placed in Puzzle stages; never pops from color matching; removed only when detached from the ceiling or caught in a Bomb blast.
   - **Rainbow (Wildcard):** Snaps like a regular bubble and connects across any adjacent color cluster(s). If any adjacent color cluster reaches `>= 3` bubbles including the Rainbow (and any other adjacent Rainbows), every qualifying cluster + the Rainbow(s) pop. If no adjacent color reaches `>= 3`, the Rainbow stays on the board as a wildcard.
   - **Bomb (1-Ring Blast):** On snap, detonates immediately, removing itself and every occupied 1-ring hex neighbor (including Stone blockers).
   - **Ceiling-Anchor Detachment:** Immediately after pops or a Bomb blast, perform BFS from all remaining bubbles in logical row `0` (anchored to the ceiling). Any bubble unreachable from row `0` detaches and drops for bonus points.

## 3. Ballistics, Aiming & Scoring
7. **Continuous Ballistics & 1-Bounce Guide:** Compute exact wall reflections against left/right board walls (`x = radius` and `x = boardWidth - radius`) and collision against the ceiling (`y = ceilingY + radius`) or existing bubbles (center distance `<= collisionDiameter`). Aim angles clamp safely away from horizontal (`[10°, 170°]`). The live trajectory guide MUST trace up to **1 wall bounce** and terminate at the first ceiling or bubble hit.
8. **Snap Integrity:** On collision, snap to the nearest valid unoccupied hex cell within the grid; never overwrite an occupied cell or snap outside valid column bounds for that row's parity.
9. **Scoring & Stars:**
   - Base pop score: `10` points per popped bubble (multiplied by active consecutive-pop combo multiplier `1 + min(combo - 1, 5) * 0.5` rounded to integer).
   - Exponential floating-drop bonus: `20 * min(2^(dropped - 1), 1024)` (for `dropped >= 1`), rewarding large overhang drops cleanly without integer overflow.
   - Puzzle star rating (1–3 stars) based on stage score / shots efficiency thresholds; persist best score & highest star count per stage.

## 4. Controls, Visuals, Accessibility & Audio
10. **Controls:**
    - Touch (iOS/iPadOS): Drag on playfield to aim, release to fire, drag below cannon line to cancel; tap Next bubble / Swap button to swap.
    - macOS: Mouse drag/click to aim & fire, plus keyboard (`←`/`→` aim, `↑`/`Return` fire, `Space`/`Tab` swap, `P`/`Esc` pause, `R` restart).
11. **Visuals & Accessibility:** Tactile Modern Glassy Arcade via SwiftUI `Canvas` + `TimelineView`, supporting Light and Dark modes, subtle world-themed backdrops, pop burst animations, falling-drop physics, and distinct colorblind-safe geometric symbols per bubble color (Settings: Subtle / High Contrast / Off).
12. **Real-Time-Safe Procedural Audio & Haptics:** Synthesize all SFX procedurally in C (`Sources/BubbleAudioDSP`) via `AVAudioEngine` / `AVAudioSourceNode` with zero bundled audio files, lock-free atomic SPSC event ring, zero callback allocations/locks/ObjC calls, denormal flushing, and soft-knee clipping headroom (< 0.95). Provide independent Sound and iOS Haptics toggles. Automated offline tests MUST remain strictly silent.
13. **Persistence & Safety:** Store progress (`bubblepop.progress.v1`) and settings (`bubblepop.settings.v1`) in `UserDefaults`. Corrupt or truncated JSON MUST fall back cleanly to safe defaults without crashing.

## 5. Build, Signing & Verification Invariants
14. External build root `~/Library/Developer/Projects/BubblePop/`; fail-closed `Tests/check_signing.py`; deterministic `generate_project.py`; silent offline tests (`bash test.sh`), macOS release build (`bash build.sh`), iOS Simulator compile (`bash run-simulator.sh --build-only`), and offscreen Vision OCR snapshots (`Tests/ProductUI.swift`). Physical device feel, VoiceOver, and audio auditioning remain separate manual verification.
