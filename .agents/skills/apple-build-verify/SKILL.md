---
name: apple-build-verify
description: >-
  Runbook for building, signing, and verifying BubblePop on macOS and iOS Simulator/Device
  using external build directories, fail-closed signing checks, and silent test suites.
  Use when building release bundles, updating build scripts, regenerating the Xcode project,
  or running full offline verification gates.
---

# Apple Build & Verification Runbook

## External Build Root

All generated outputs live outside the repository under `~/Library/Developer/Projects/BubblePop/`:

- Mac release app: `~/Library/Developer/Projects/BubblePop/Build/Products/Release/BubblePop.app`
- Mac SwiftPM scratch: `~/Library/Developer/Projects/BubblePop/Build/Intermediates.noindex`
- Test SwiftPM scratch: `~/Library/Developer/Projects/BubblePop/Build/TestIntermediates.noindex`
- Compiler/package caches: `~/Library/Developer/Projects/BubblePop/Cache/{clang,swiftpm}`
- iOS Simulator derived data: `~/Library/Developer/Projects/BubblePop/Build/Simulator`
- iOS Device derived data: `~/Library/Developer/Projects/BubblePop/Build/Device`

Never allow build scripts to leave `.build/`, `.cache/`, or `build/` inside the repository.

## Silent Verification Gates

Run these in order before committing or closing a milestone:

1. **Shell syntax check:**
   ```bash
   bash -n build.sh test.sh run-simulator.sh run-device.sh
   ```
2. **Core unit tests + build/signing/generator fixtures:**
   ```bash
   bash test.sh
   ```
3. **External macOS Release build + strict signature verification:**
   ```bash
   bash build.sh
   ```
4. **Generated Xcode project + unsigned iOS Simulator compile check:**
   ```bash
   bash run-simulator.sh --build-only
   ```
5. **Offscreen macOS UI snapshot + Vision OCR check (when UI changes):**
   Compile and run `Tests/ProductUI.swift` against the release objects/sources, writing PNGs and OCR text into a temporary or `.pi/evidence/<bead-id>/` folder, and visually inspect the screenshots.

## Backup Before Overwriting Active Candidates

Before replacing a verified candidate bundle during a risky change:

```bash
ditto "$HOME/Library/Developer/Projects/BubblePop/Build/Products/Release/BubblePop.app" \
      "$HOME/Library/Developer/Projects/BubblePop/Backups/<bead-id>/BubblePop.app"
shasum -a 256 "$HOME/Library/Developer/Projects/BubblePop/Build/Products/Release/BubblePop.app/Contents/MacOS/BubblePop"
```

## Signing Failures & FinderInfo

If `codesign --verify --strict` or `Tests/check_signing.py` reports `com.apple.FinderInfo` or resource-fork errors:
- Confirm the bundle path is under `~/Library/Developer/Projects/BubblePop/`, not inside `Documents/` or the workspace.
- Verify `xattr -cr "$app"` runs immediately before `codesign`.
- Never silence or bypass `check_signing.py`.
