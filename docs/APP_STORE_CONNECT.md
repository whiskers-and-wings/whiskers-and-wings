# Whiskers & Wings — App Store Connect & TestFlight Submission Kit

Everything needed to fill out **App Store Connect**, **TestFlight**, **App Privacy**, and **App Review** for `com.stevenhay.whiskersandwings` (`0.4.0`).

---

## 1. App Information (App Store → App Information)

| Field | Value |
| :--- | :--- |
| **Name** (`16 / 30`) | `Whiskers & Wings` |
| **Subtitle** (`25 / 30`) | `Watercolor Bubble Shooter` |
| **Bundle ID** | `com.stevenhay.whiskersandwings` |
| **SKU** | `whiskers-and-wings` |
| **Primary Language** | `English (U.S.)` |
| **Primary Category** | `Games` |
| **Subcategories** | `Puzzle` (primary), `Casual` (secondary) |
| **Secondary Category** | *(Leave blank)* |
| **Content Rights** | `No` — does not contain, show, or access third-party content |
| **Age Rating** | **`4+`** — select `None` for all content descriptors; Unrestricted Web Access: `No`; Gambling: `No`; Made for Kids: `No` |

---

## 2. Version Listing (iOS App → 0.4.0)

### Promotional Text (`144 / 170` chars)
```text
Bank sea-glass bubbles through watercolor stages to welcome sanctuary companions and read animal facts + Infinite Chapters. Offline and ad-free.
```

### Description (`3,197 / 4,000` chars)
```text
Whiskers & Wings is a watercolor animal-sanctuary bubble shooter built natively for iPhone and iPad. Aim luminous sea-glass bubbles through tall scrolling bamboo groves, sunlit lofts, and blossom canopies to welcome 18 collectible companions and fill an illustrated naturalist Field Guide.

TACTILE AIMING, 4-SLOT BOOSTER DOCK & BIG AVALANCHE DROPS
• Live 2-bounce trajectory guide traces wall ricochets, highlights your exact landing hex, and previews your matching cluster before you release.
• Scroll upward through tall 18–24 row boards as you clear lower clusters, revealing hidden upper pockets and bank corridors.
• Detach hanging overhangs to send clusters bouncing into five foraging floor baskets (50, 100, 250, 100, and 50 points).
• Charge and equip four offline boosters from your dock: drop 20 bubbles for a 2-ring Bomb, bridge colors with Rainbow wildcards, sweep a row with Row Lightning, chain 7 popping shots for a piercing Column Beam, or win 3 stages in a row to start your next stage with a wide Super Beam.
• Master 12 special blocks including Frosted Ice, Stone blockers, Wood crates, Clouds, Chameleon tiles, Ghosts, Duo shells, Paint splashes, Black Holes, and Move Modifiers.

MY SANCTUARY & 18 COLLECTIBLE COMPANIONS
• Explore three painted sanctuary worlds led by Rusty the Red Panda, Mochi the Cat, and Pip the Eastern Bluebird.
• Welcome 18 animal companions through playful skill goals including avalanche drops, bank shots, 3-star clears, Daily Challenge streaks, and Endless milestones.
• Visit My Sanctuary to see your collected animals in their habitats, hear their synthesized calls, and swap any companion beside your launcher with optional gentle traits.

ILLUSTRATED FIELD GUIDE (84 REAL ANIMAL FACTS)
• Collect 84 joyful, funny, scientifically accurate naturalist cards covering animal quirks, senses, courtship rituals, and surprising evolutionary links to humans.
• Learn about red panda "huff-quacks," why cats recognize their own names even when ignoring you, and how Gentoo penguins propose with smooth pebbles.

ENDLESS WAYS TO PLAY ANYTIME
• 30 Curated Stages + Seamless Infinite Chapters (Stage 31+): Tall scrolling board clears, Firefly Lantern rescues, calm shot-limit zen puzzles, and clear-top-row challenges across Red Panda Grove, Sunlit Cat Loft, and Songbird Canopy.
• Daily Seeded Challenge: One fresh offline 20-row scrolling puzzle per calendar day with streak tracking and a featured animal fact.
• Endless Arcade: Continuous play with replayable seeds, combo multipliers, and personal best tracking.

OFFLINE, PRIVATE & ACCESSIBLE
• Runs 100% offline with all progress and streaks saved locally on your device. Every mode, booster, and companion ships inside the app—zero ads, zero accounts, and zero in-app purchases.
• Real-time synthesized sound effects and a whisper-soft ambient sanctuary pad tuned to each world, with independent audio and haptics controls.
• Full Apple Accessibility: VoiceOver playfield summaries (including equipped boosters and hidden scroll rows), adjustable aiming, and custom actions; Differentiate Without Color naturalist emblems; Reduce Motion; Increase Contrast; Dynamic Type; and Light and Dark modes.
```

### Keywords (`99 / 100` chars)
```text
cozy,puzzle,pop,arcade,offline,animal,sanctuary,bird,cat,panda,nature,daily,relaxing,zen,colorblind
```

### URLs & Copyright (all verified live HTTP 200)
| Field | Value |
| :--- | :--- |
| **Support URL** | `https://whiskers-and-wings.github.io/support.html` |
| **Marketing URL** | `https://whiskers-and-wings.github.io/` |
| **Privacy Policy URL** | `https://whiskers-and-wings.github.io/privacy.html` |
| **Copyright** | `2026 Steven Hay` |

### What's New in This Version (Release Notes)
```text
What's New in Whiskers & Wings 0.4.0:

• 4-Slot Offline Booster Dock: Drop 20 bubbles to charge a 2-ring Bomb, bridge colors with Rainbow wildcards, sweep rows with Row Lightning, chain 7 popping shots for a piercing Column Beam, or win 3 stages in a row to start your next stage with a wide Super Beam.
• 12 Special Blocks & Obstacles: Master Frosted Ice, Stone blockers, Wood crates, Clouds, Chameleon tiles, Ghosts, Duo shells, Paint splashes, Black Holes, and Move Modifiers.
• 2-Bounce Aim & Orbit-Swap Launcher: Live 2-bounce trajectory preview with cluster/blast/beam indicators, tap-to-swap curved orbit animation, reload glide, and shot counter inside the launcher ring.
• 30 Curated Stages + Seamless Infinite Chapters (Stage 31+): Tall 18–24 row scrolling boards with smooth upward panning, Firefly Lantern rescues, calm Zen shot-limit puzzles, and clear-top-row challenges.
• 32-Voice Procedural Audio & Haptics: Real-time synthesized sound effects (including ascending pop chimes, obstacle/booster cues, and species calls) plus tactile haptics and ambient sanctuary pads.
• Accessibility & Polish: Refined narrow-iPhone controls, high-contrast basket labels, upgraded VoiceOver booster/scroll summaries, and non-color emblems across all special blocks.
```

---

## 3. App Privacy & Export Compliance

### App Privacy (App Store → App Privacy)
- **Privacy Policy URL:** `https://whiskers-and-wings.github.io/privacy.html`
- **Do you or your third-party partners collect data from this app?**
  - Select **`No, we do not collect data from this app`** (`Data Not Collected`).
- Matches bundled `PrivacyInfo.xcprivacy` (`NSPrivacyTracking = false`, `NSPrivacyCollectedDataTypes = []`, `UserDefaults` reason `CA92.1`).

### Export Compliance
- **`ITSAppUsesNonExemptEncryption = false`** is already embedded in `iOS-Info.plist`.
- If App Store Connect ever prompts for encryption: select **No** (the app uses no encryption and makes no network requests).

---

## 4. App Review Information

- **Sign-in required:** `No` (unchecked)
- **Contact Information:** Your name, phone number, and email.
- **Attachment:** Physical-device screen recording (`.mp4`/`.mov`, under 500 MB) captured on a real iOS device starting from Home Screen launch.
- **Notes for App Review:**
```text
Updated submission to version 0.4.0 (Build 2) and added all requested details below and to App Review Information Notes.

1. Physical-Device Screen Recording:
Attached (captured on a physical iOS device running the latest iOS). The video starts from the Home Screen launching Whiskers & Wings and walks through playing a stage (aiming, popping bubbles, basket drops, and using a booster).
- Account registration, login, and deletion: Not applicable (the app has no accounts or login).
- User-generated content: Not applicable (the app has no user-generated content, messaging, or social features).
- Paid content / features: Not applicable (all features are included offline with no paywalls or In-App Purchases).

2. Purpose and Target Audience:
Whiskers & Wings is a calm, offline, watercolor animal-sanctuary bubble-shooter puzzle game for general audiences (age 4+) who want an ad-free, privacy-respecting game with no accounts, energy timers, or subscriptions. Players solve hex-grid stages across three sanctuary worlds (30 curated stages plus seamless Infinite Chapters, a Daily Challenge, and Endless Arcade) to unlock 18 collectible wildlife companions and an 84-fact naturalist Field Guide.

3. Setup and Accessing Main Features:
No login, credentials, or sample files are required—every mode works immediately offline on launch. For quick review of all content (all 30 curated stages, Infinite Chapters 31+, all 18 companions in My Sanctuary, and all 84 facts in the Field Guide), open Settings from the Home screen and turn on "Unlock All Stages".

4. External Services, Tools, or Platforms:
None. Whiskers & Wings runs 100% locally on-device using standard Apple frameworks (SwiftUI, AVFoundation/AudioToolbox, CoreHaptics) and custom on-device procedural audio. It uses no backend servers, analytics, ad networks, AI services, payment processors, or third-party SDKs, and makes no automatic network requests. (Clearing Stage 30 offers a single optional, user-initiated mailto: draft for players who wish to email a request for more curated stages; nothing is sent automatically and this prompt can be dismissed or turned off in Settings.)

5. Regional Differences:
None. The app functions identically in all supported regions with no regional feature or content differences. (Vietnam is excluded under Pricing & Availability.)

6. Regulated Industry / Protected Third-Party Material:
Not applicable. The app does not operate in a regulated industry and contains only original code, original watercolor artwork, procedural audio, and general natural-history wildlife facts written for this app.

7. In-App Purchases:
None. The app has no In-App Purchases and no subscriptions.
```

---

## 5. TestFlight Information (TestFlight → Test Information)

### Beta App Description
```text
Whiskers & Wings is an offline watercolor animal-sanctuary bubble shooter with 30 curated stages + seamless Infinite Chapters (Stage 31+), 18 collectible companions, an illustrated 84-fact naturalist Field Guide, Daily Challenge, and Endless Arcade.
```

### What to Test (v0.4.0 Build 2)
```text
Thanks for testing Whiskers & Wings 0.4.0 (Build 2)!
• 4-slot offline Booster Dock: drop 20 bubbles to charge the 2-ring Bomb, try Rainbow and Row Lightning, chain 7 popping shots for the piercing Column Beam (with Cancel), and win 3 stages in a row to unlock the wider Super Beam.
• 12 special blocks: encounter Frosted Ice, Stone blockers, Wood crates, Clouds, Chameleon tiles, Ghosts, Duo shells, Paint splashes, Black Holes, and Move Modifiers.
• 2-bounce aim & orbit-swap launcher: test bank-shot trajectory previews, tapping the launcher ring to swap bubbles, reload glide, and the centered shot counter.
• Tall scrolling stages & Infinite Chapters: clear lower clusters to scroll smoothly upward through 18–24 row boards, and continue seamlessly from Stage 30 into Infinite Chapters (Stage 31+).
• 32-voice procedural audio & haptics: audition ascending pop chimes, obstacle/booster cues, species calls in My Sanctuary, ambient sanctuary pads, and the Field Guide.
```

### Inviting Family / Beta Testers
- **Fastest (zero Beta App Review wait):**
  1. Go to **App Store Connect → Users and Access → +** and invite your tester (e.g., `tester@example.com`, *Developer* or *App Manager* role) if they aren't already on your team.
  2. Open **Whiskers & Wings → TestFlight → Internal Testing → +** to create a group (e.g., `Family`) and add both your Apple ID and the invited team member.
  3. Install Apple's **TestFlight** app on both iPhones and accept the invite email.
- **Alternative (External Testing — no ASC team role needed):**
  1. Open **Whiskers & Wings → TestFlight → External Testing → +** → create a group, add your tester email, fill out Test Information above, and submit Build 1 for the quick one-time Beta App Review.

---

## 6. Store Visual Assets (Exact Upload Paths)

- **App Icon (`1024 × 1024` px):** `Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png` *(already embedded in the uploaded `.ipa`; App Store Connect picks it up automatically)*
- **Header & Search Results Creative Assets (opaque sRGB PNG, `hasAlpha: no`, zero text/borders):**
  - **Product Page Header (`3840 × 1646` px, 21:9):** `docs/app-store/creative/product-page-header-3840x1646.png`
  - **Search Results (`3840 × 2560` px, 3:2):** `docs/app-store/creative/search-results-3840x2560.png`
  - **Universal Single Asset (`5244 × 2950` px, 16:9, optional):** `docs/app-store/creative/universal-header-search-5244x2950.png`
- **iPhone Medium Display — 6.1" / 6.3" Standard (`1206 × 2622` px, `hasAlpha: no` — 7 screenshots):**
  - Folder: `docs/app-store/screenshots/iphone-medium/` (`01`–`07`, including `07-super-beam-play.png`)
- **iPhone Large / 6.9" Display (`1320 × 2868` px, `hasAlpha: no` — 7 screenshots, optional):**
  - Folder: `docs/app-store/screenshots/iphone-6.9/` (`01`–`07`)
- **iPhone Duo — Outer / Closed Display (`1398 × 2034` px, `hasAlpha: no` — 7 screenshots):**
  - Folder: `docs/app-store/screenshots/iphone-duo-outer/` (`01`–`07`)
- **iPhone Duo — Inner / Unfolded Display (`2007 × 2853` px, `hasAlpha: no` — 7 screenshots):**
  - Folder: `docs/app-store/screenshots/iphone-duo-inner/` (`01`–`07`)
- **iPad 13" Display (`2064 × 2752` px, `hasAlpha: no` — 6 screenshots):**
  - Folder: `docs/app-store/screenshots/ipad-13/` (`01`–`06`)
