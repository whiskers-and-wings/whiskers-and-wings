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
  <a href="https://whiskers-and-wings.github.io/">Website</a> &nbsp;·&nbsp;
  <a href="https://whiskers-and-wings.github.io/support.html">Support</a> &nbsp;·&nbsp;
  <a href="https://whiskers-and-wings.github.io/privacy.html">Privacy</a> &nbsp;·&nbsp;
  <a href="https://github.com/whiskers-and-wings">Organization</a>
</p>

<p align="center">
  <img src="docs/screenshots/home-light.png" alt="Whiskers &amp; Wings Home screen in Light Mode featuring Rusty, Mochi, and Pip medallions" width="215" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/red-panda-grove-light.png" alt="Red Panda Grove Stage 1 gameplay in Light Mode showing 1-bounce aim guide and Rusty" width="215" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/sunlit-cat-loft-dark.png" alt="Sunlit Cat Loft Stage 18 gameplay in Dark Mode showing frosted Ice, Lightning, and Stone bubbles with Mochi" width="215" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/field-guide-light.png" alt="Collectible naturalist Field Guide in Light Mode showing unlocked Red Panda facts" width="215" />
</p>
<p align="center">
  <img src="docs/screenshots/songbird-canopy-ipad-dark.png" alt="Songbird Canopy Stage 30 on iPad in Dark Mode featuring Pip the Songbird and Chameleon tiles" width="520" />
</p>

---

**Whiskers & Wings** is a native Swift / SwiftUI classic Bubble Shooter for iPhone, iPad, and Mac — set across three *Wingspan*-inspired animal sanctuary worlds (**Red Panda Grove**, **Sunlit Cat Loft**, and **Songbird Canopy**) with companions **Rusty**, **Mochi**, and **Pip**, a 30-fact naturalist **Field Guide**, procedural real-time-safe C11 audio, and inclusive Apple Accessibility support.

## Three Animal Sanctuaries

| Sanctuary | Companion | Stages | Habitat & Mechanics |
| :--- | :--- | :--- | :--- |
| **Red Panda Grove** | **Rusty** (*Ailurus fulgens*) | Stages 1–10 | Misty bamboo arcs, direct matches, 1-wall bank shots, and hanging drops |
| **Sunlit Cat Loft** | **Mochi** (*Felis catus*) | Stages 11–20 | Sunlit conservatory beams, Stone blockers, Frosted Ice, Lightning rows, Rainbow & Bomb bubbles |
| **Songbird Canopy** | **Pip** (*Passeriformes*) | Stages 21–30 | Cherry-blossom boughs, Stone vaults, Chameleon color-shifting tiles, and tight bank corridors |

## Highlights

- **30 Handcrafted Stages + Daily & Endless Modes:** Tall 11×23 alternating hex grid with 1-wall-bounce aim guide, combo-charged piercing Fireball, floor scoring buckets (`50 · 100 · 250 · 100 · 50`), offline deterministic Daily Challenge with streak tracking, and seeded Endless Arcade.
- **30-Fact Naturalist Field Guide:** Clearing each stage unlocks a verified specimen note for Red Pandas, Cats, or Songbirds — complete with scientific binomials — browsable anytime in the Field Guide.
- **Real-Time-Safe Procedural Audio:** Pure C11 synthesizer (`Sources/WhiskersAudioDSP`) generating 14 sound effects plus an optional whisper-soft world-tuned Ambient Sanctuary Pad with zero bundled audio files and lock-free atomic audio rendering.
- **Inclusive Apple Accessibility:** VoiceOver adjustable aiming and announcements, automatic Reduce Motion, Differentiate Without Color (geometric bubble symbols), Increase Contrast outlines, Dynamic Type resilience up to `.accessibility3`, 44×44pt hit targets, and full macOS keyboard play (`←`/`→`, `Shift+←`/`→` 1° fine aim, `↑`/`Return`, `Space`, `F`, `P`, `R`).
- **Private & Offline:** Zero accounts, zero analytics, zero ads, and zero network requests.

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
- **Operating rules:** [`AGENTS.md`](AGENTS.md)
- **Workspace skills:** `.agents/skills/apple-build-verify/` and `.agents/skills/evidence-workflow/`

---

## License

Source code is licensed under the **GNU Affero General Public License v3.0 (AGPL-3.0)** — see [`LICENSE`](LICENSE). Official App Store releases are distributed by Whiskers & Wings under Apple’s Standard EULA. By submitting a pull request to this repository, you agree that your contributions may be licensed under AGPL-3.0 and distributed in official App Store builds.

SplitMix64 and Xoshiro256++ PRNG algorithms are public domain (<https://prng.di.unimi.it/>). No third-party audio recordings or GPL-incompatible dependencies are shipped in the app.
