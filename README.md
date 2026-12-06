# Whiskers & Wings

A native Swift / SwiftUI classic Bubble Shooter for iPhone, iPad, and Mac — set across three *Wingspan*-inspired animal sanctuary worlds (**Red Panda Grove**, **Sunlit Cat Loft**, and **Songbird Canopy**) with companions **Rusty**, **Mochi**, and **Pip**, a 30-fact naturalist **Field Guide**, procedural real-time-safe audio, and inclusive Apple Accessibility support.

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

## Agent Environment

- **Operating rules:** [`AGENTS.md`](AGENTS.md)
- **Workspace skills:** `.agents/skills/apple-build-verify/` and `.agents/skills/evidence-workflow/`
- **Issue tracking:** Local-only Beads (`bd list`, `bd create`, `bd show`, gitignored `/.beads/`)
- **Local plans, evidence & reviews:** `.pi/{plans,evidence,research,reviews}` (gitignored)
- **Living docs:** [`docs/REQUIREMENTS.md`](docs/REQUIREMENTS.md) and [`docs/DESIGN.md`](docs/DESIGN.md)
