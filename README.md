# Bubble Pop

A native Swift / SwiftUI classic Bubble Shooter (Puzzle Bobble / Bust-A-Move style) clone for iPhone, iPad, and Mac — built using the agent workflow and engineering lessons learned from `../still-soundscapes`.

## Quick Start

Requires macOS 14+ and Xcode 15+ (Swift 5.9).

### Run Silent Offline Tests
```bash
bash test.sh
```

### Build & Verify macOS App (External Build Root)
```bash
bash build.sh
open "$HOME/Library/Developer/Projects/BubblePop/Build/Products/Release/BubblePop.app"
```

### Capture Headless macOS Screenshot
```bash
"$HOME/Library/Developer/Projects/BubblePop/Build/Products/Release/BubblePop.app/Contents/MacOS/BubblePop" \
  --screenshot /tmp/bubblepop.png
```

### Build / Run on iOS Simulator
```bash
bash run-simulator.sh --build-only     # generate BubblePop.xcodeproj & compile check
bash run-simulator.sh                  # list available simulators
bash run-simulator.sh SIMULATOR_UUID   # install & launch
```

### Install on a Physical iPhone or iPad
```bash
bash run-device.sh
bash run-device.sh DEVICE_ID TEAM_ID com.yourname.bubblepop
```

## Agent Environment

- **Operating rules:** [`AGENTS.md`](AGENTS.md)
- **Workspace skills:** `.agents/skills/apple-build-verify/` and `.agents/skills/evidence-workflow/`
- **Issue tracking:** Local-only Beads (`bd list`, `bd create`, `bd show`, prefix `bubble`, gitignored `/.beads/`)
- **Local plans, evidence & reviews:** `.pi/{plans,evidence,research,reviews}` (gitignored)
- **Living docs:** [`docs/REQUIREMENTS.md`](docs/REQUIREMENTS.md) and [`docs/DESIGN.md`](docs/DESIGN.md)
