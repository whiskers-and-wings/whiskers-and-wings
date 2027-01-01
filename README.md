<p align="center">
  <a href="https://whiskers-and-wings.github.io/">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/art/repo-banner-dark.svg" />
      <source media="(prefers-color-scheme: light)" srcset="docs/art/repo-banner-light.svg" />
      <img alt="Whiskers &amp; Wings — A Wingspan-inspired bubble shooter for iPhone, iPad, and Mac across Red Panda Grove, Sunlit Cat Loft, and Songbird Canopy." src="docs/art/repo-banner-light.svg" width="100%" />
    </picture>
  </a>
</p>

<p align="center">
  <a href="https://apps.apple.com/us/app/whiskers-wings/id6843560940">App Store ($0.99)</a> &nbsp;·&nbsp;
  <a href="https://whiskers-and-wings.github.io/">Website</a> &nbsp;·&nbsp;
  <a href="https://whiskers-and-wings.github.io/support.html">Support</a> &nbsp;·&nbsp;
  <a href="https://whiskers-and-wings.github.io/privacy.html">Privacy</a> &nbsp;·&nbsp;
  <a href="https://github.com/whiskers-and-wings">Organization</a>
</p>

<p align="center">
  <img src="docs/screenshots/home-light.png" alt="Whiskers &amp; Wings Home screen in Light Mode featuring Rusty, Mochi, and Pip" width="180" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/red-panda-grove-light.png" alt="Red Panda Grove tall scrolling Stage 1 gameplay in Light Mode showing 1-bounce aim guide, Beam meter, and Rusty" width="180" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/super-beam-dark.png" alt="Win-streak Super Beam equipped in Dark Mode showing wide laser trajectory, Cancel control, and scrolling canopy" width="180" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/sunlit-cat-loft-dark.png" alt="Sunlit Cat Loft Stage 18 gameplay in Dark Mode showing Frosted Ice, Lightning, and Stone bubbles with Mochi" width="180" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/field-guide-light.png" alt="Collectible naturalist Field Guide in Light Mode showing unlocked Red Panda facts" width="180" />
</p>
<p align="center">
  <img src="docs/screenshots/songbird-canopy-ipad-dark.png" alt="Songbird Canopy Stage 30 on iPad 13-inch in Dark Mode featuring Pip the Eastern Bluebird and Chameleon tiles" width="440" />
</p>

---

**Whiskers & Wings** is a native Swift / SwiftUI classic Bubble Shooter for iPhone, iPad, and Mac — set across three *Wingspan*-inspired animal sanctuary worlds (**Red Panda Grove**, **Sunlit Cat Loft**, and **Songbird Canopy**) with **18 collectible companions** led by **Rusty**, **Mochi**, and **Pip**, an interactive **My Sanctuary** diorama, an **84-fact naturalist Field Guide**, procedural real-time-safe C11 audio, and inclusive Apple Accessibility support.

## Three Animal Sanctuaries

| Sanctuary | Companion | Stages | Habitat & Mechanics |
| :--- | :--- | :--- | :--- |
| **Red Panda Grove** | **Rusty** (*Ailurus fulgens*) | Stages 1–10 | Misty bamboo arcs, 2-bounce bank shots, Wood crates, Clouds, and hanging drops |
| **Sunlit Cat Loft** | **Mochi** (*Felis catus*) | Stages 11–20 | Conservatory beams, Stone blockers, Frosted Ice, Duo shells, Paint splashes, Row Lightning, Rainbow & Bomb |
| **Songbird Canopy** | **Pip** (*Sialia sialis*) | Stages 21–30 | Blossom boughs, Chameleon tiles, Ghosts, Black Holes, Move Modifiers, and tight bank corridors |

## Highlights

- **30 Curated Tall Scrolling Stages + Seamless Infinite Chapters (`Stage 31+`), Daily & Endless Modes:** Crisp 11×15 visible alternating hex viewport over 18–24 row tall scrolling stages (20-row Daily Challenge, 8-row Endless start) with 2-bounce aim guide, launcher-ring tap orbit swap, 4-slot offline Booster Dock (20-drop 2-ring Bomb, Rainbow wildcard, Row Lightning, 7-combo piercing Column Beam with Cancel, and 3-win-streak Super Beam), 12 special blocks, five foraging baskets (`50 · 100 · 250 · 100 · 50`), Firefly Lantern rescues, Zen shot-limit, and Clear Top Row objectives.
- **My Sanctuary & 84-Fact Naturalist Field Guide:** Welcome 18 collectible wildlife companions via skill milestones (with optional gentle traits) and unlock 84 verified naturalist notes (30 stage notes + 54 species cards) with scientific binomials.
- **Real-Time-Safe Procedural Audio:** Pure C11 32-voice synthesizer (`Sources/WhiskersAudioDSP`) generating 28 sound cues (including ascending pop chimes, obstacle/booster effects, and species vocalizations) plus an optional whisper-soft world-tuned Ambient Sanctuary Pad with zero bundled audio files and lock-free atomic rendering.
- **Inclusive Apple Accessibility:** VoiceOver adjustable aiming, armed-booster & hidden-row summaries, automatic Reduce Motion, Differentiate Without Color (naturalist emblems across all colors and special blocks), Increase Contrast outlines, Dynamic Type resilience, 44×44pt hit targets, and full macOS keyboard play (`←`/`→`, `Shift+←`/`→` 1° fine aim, `↑`/`Return`, `Space`, `1`–`4` Booster Dock, `B`/`S`/`F` beams, `C`/`Esc` cancel/pause, `P`, `R`).
- **$0.99 One-Time, Private & Offline:** Available on the [App Store](https://apps.apple.com/us/app/whiskers-wings/id6843560940) for iPhone and iPad — zero accounts, zero analytics, zero ads, zero subscriptions, and zero network requests.

---

## Quick Start

Requires macOS 14+ and Xcode 15+ (Swift 5.9).

### Run Silent Offline Tests
```bash
bash test.sh
```

### Build & Verify macOS App (External Build Root)
```bash
bash build.sh
open "$HOME/Library/Developer/Projects/WhiskersAndWings/Build/Products/Release/WhiskersAndWings.app"
```

### Capture Headless macOS Screenshot
```bash
"$HOME/Library/Developer/Projects/WhiskersAndWings/Build/Products/Release/WhiskersAndWings.app/Contents/MacOS/WhiskersAndWings" \
  --screenshot /tmp/whiskers-and-wings.png --screen home
```
Supported `--screen` values: `home`, `worlds`, `guide`, `play`, `settings`.

### Build / Run on iOS Simulator
```bash
bash run-simulator.sh --build-only     # generate WhiskersAndWings.xcodeproj & compile check
bash run-simulator.sh                  # list available simulators
bash run-simulator.sh SIMULATOR_UUID   # install & launch
```

### Install on a Physical iPhone or iPad
```bash
bash run-device.sh
bash run-device.sh DEVICE_ID TEAM_ID com.yourname.whiskersandwings
```

## Documentation & Engineering Hygiene

- **Living docs:** [`docs/REQUIREMENTS.md`](docs/REQUIREMENTS.md), [`docs/DESIGN.md`](docs/DESIGN.md), and [`docs/privacy-policy.html`](docs/privacy-policy.html)
- **Operating rules & build matrix:** [`AGENTS.md`](AGENTS.md) and [`docs/BUILD_AND_VERIFICATION.md`](docs/BUILD_AND_VERIFICATION.md)

---

## License

Source code is licensed under the **GNU Affero General Public License v3.0 (AGPL-3.0)** — see [`LICENSE`](LICENSE). Official App Store releases are distributed by Whiskers & Wings under Apple’s Standard EULA. By submitting a pull request to this repository, you agree that your contributions may be licensed under AGPL-3.0 and distributed in official App Store builds.

SplitMix64 and Xoshiro256++ PRNG algorithms are public domain (<https://prng.di.unimi.it/>). No third-party audio recordings or GPL-incompatible dependencies are shipped in the app.
