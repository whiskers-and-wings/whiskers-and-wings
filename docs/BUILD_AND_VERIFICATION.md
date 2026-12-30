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
- `bash verify-ui.sh` — offscreen macOS UI snapshot + Vision OCR verification + real-click interactive button & 44pt hit-target suite (`Tests/ProductUI.swift`)
- `bash run-simulator.sh --test-ui [SIMULATOR_UUID]` — headless iOS Simulator `XCUITest` button-tap, explicit 44×44pt hit-target, and scoped `performAccessibilityAudit(for: [.elementDetection, .hitRegion, .sufficientElementDescription, .trait])` suite (`Tests/WhiskersUITests/ButtonInteractionUITests.swift`, including iPad landscape audits; skips non-interactive progress-bar hit checks and documents heuristic exclusions for `.contrast`/`.dynamicType`/`.textClipped`); defaults to an available standard `iPhone` simulator when UUID is omitted
- `generate_project.py` explicitly sets `disableMainThreadChecker = "NO"` on `<TestAction>` and `<LaunchAction>` in the generated shared `WhiskersAndWings.xcscheme` (verified against Xcode 27.3 `IDEFoundation`)

### Pre-submission QA & sanitizer checks (external build root)
Optional maintainer preflight tools (`apple-preflight`, `asc`, and `asc-dev-pass`) are invoked via their local install paths rather than assumed on `PATH`:
- `<apple-preflight> source . --blocked-term <trademark>` — Required-Reason API, l10n parity, tracking negative assertions, blocked terms, and static C11 audio-DSP safety
- `<apple-preflight> archive <path.xcarchive|.app|.ipa>` — Mach-O symbols, linked libraries, ATS, stray files, and signing checks
- `<apple-preflight> overlap . --compare-root <sibling-repo>` — Guideline 4.3(a) SHA-256 asset overlap scan
- `<apple-preflight> asc-check --app <ASC_APP_ID> --version <ver> --platform IOS --offline-app --game --check-urls` — repeatable read-only App Store Connect compliance check via `asc-dev-pass`
- `ASC_TELEMETRY_DISABLED=1 asc screenshots validate --path <dir> --device-type <TYPE>` — dimensions, `hasAlpha: no`, and duplicate-pixel validation before upload
- `swift test --sanitize=address` and `swift test --sanitize=thread` (run separately with `--scratch-path "$HOME/Library/Developer/Projects/WhiskersAndWings/Build/Test{ASan,TSan}.noindex"` and `--cache-path "$HOME/Library/Developer/Projects/WhiskersAndWings/Cache/swiftpm"`, plus `CLANG_MODULE_CACHE_PATH` / `SWIFT_MODULECACHE_PATH` under `Cache/clang`)

### Live / physical-device checks (separate evidence; never implied by offline passes)
- Subjective game feel, aiming precision, frame pacing, haptics, audio auditioning, VoiceOver, and physical iPhone/iPad deployment (`run-device.sh`).

## TestFlight Archive & Upload

Use [../archive-testflight.sh](../archive-testflight.sh) to generate the Xcode project, build a Release `iphoneos` archive under `~/Library/Developer/Projects/WhiskersAndWings/Build/TestFlight/`, verify strict iOS signing and bundled assets (`Info.plist`, `PrivacyInfo.xcprivacy`, 18 companion PNGs, 3 backdrop PNGs, and `curated_campaign.json`), copy the `.xcarchive` into Xcode Organizer, and optionally upload to App Store Connect with `--upload`:

```bash
bash archive-testflight.sh [--upload] TEAM_ID BUNDLE_ID [BUILD_NUMBER]
```

Authentication options (mutually exclusive):
- **Ephemeral `pass`-backed API key (recommended — no plaintext `.p8` at rest):** Set `ASC_PASS_PREFIX` (reads `<prefix>-key-id`, `<prefix>-issuer-id`, and `<prefix>-private-key`) and optionally `ASC_PASS_BIN` (defaults to `pass`). The script decrypts `AuthKey_<ID>.p8` with `0600` permissions inside a `0700` temp directory outside the repo root only while `xcodebuild` runs, then removes it on `EXIT`/`INT`/`TERM`.
- **Static API key file:** Set `ASC_KEY_PATH` (must reside outside the repository root), `ASC_KEY_ID`, and `ASC_ISSUER_ID`.
- **Xcode account auth:** Leave all `ASC_*` variables unset to use the signed-in Xcode Apple Account via `-allowProvisioningUpdates`.
