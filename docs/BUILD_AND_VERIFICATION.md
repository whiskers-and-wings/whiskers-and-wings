# Build, Signing & Verification (`whiskers-and-wings`)

Detailed external Mac build layout, code-signing procedure, and offline vs live/device verification matrix extracted from `AGENTS.md`. Start from [../AGENTS.md](../AGENTS.md) for architecture and repo rules.

## External Mac Build Root

All macOS build products, SwiftPM intermediates, and Clang/SwiftPM caches MUST live outside the source workspace:

- Root: `~/Library/Developer/Projects/WhiskersAndWings/`
- App bundle: `~/Library/Developer/Projects/WhiskersAndWings/Build/Products/Release/WhiskersAndWings.app`
- Intermediates: `~/Library/Developer/Projects/WhiskersAndWings/Build/Intermediates.noindex`
- Test scratch: `~/Library/Developer/Projects/WhiskersAndWings/Build/TestIntermediates.noindex`
- Caches: `~/Library/Developer/Projects/WhiskersAndWings/Cache/{clang,swiftpm}`
- iOS derived data: `~/Library/Developer/Projects/WhiskersAndWings/Build/{Simulator,Device}`

**Why:** Building `.app` bundles inside managed or Finder-indexed folders causes `com.apple.FinderInfo` extended attributes to reappear on the bundle root and fail `codesign --verify --strict`.

## Fail-Closed Signing & Candidate Backups

- Strip extended attributes (`xattr -cr`) and exclude/remove any `.DS_Store` files before signing, sign the bundle (macOS identity-signed builds pass `--options runtime --timestamp`, which requires network access to Apple's timestamp server), and verify with `Tests/check_signing.py` (enforces `codesign --verify --strict`, rejects stray FinderInfo/ResourceFork xattrs and `.DS_Store`, and on non-basic macOS builds requires `Developer ID Application`, Hardened Runtime `(runtime)`, and a valid `Timestamp=`). Never report a build successful if signing or verification fails.
- Never hand-edit `WhiskersAndWings.xcodeproj` — regenerate deterministically from `Sources/` via `python3 generate_project.py` (stays gitignored).
- Before overwriting a verified `WhiskersAndWings.app` during a risky iteration, back up the prior bundle with `ditto` under `~/Library/Developer/Projects/WhiskersAndWings/Backups/<tag>/` and record SHA-256 hashes.

## Verification Matrix

### Silent offline gates (safe anytime; never play audio or hijack active windows)
- `bash test.sh` — Swift core unit tests + Python build-path / signing / project-generator tests
- `bash build.sh` — external Mac release build + strict signing check
- `bash run-simulator.sh --build-only` — generated Xcode project iOS Simulator compile check
- `bash verify-ui.sh` — offscreen macOS UI snapshot + Vision OCR verification (`Tests/ProductUI.swift`)

### Live / physical-device checks (separate evidence; never implied by offline passes)
- Subjective game feel, aiming precision, frame pacing, haptics, audio auditioning, VoiceOver, and physical iPhone/iPad deployment (`run-device.sh`).
