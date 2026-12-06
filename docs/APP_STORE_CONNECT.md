# Whiskers & Wings — App Store Connect & TestFlight Submission Kit

Everything needed to fill out **App Store Connect**, **TestFlight**, **App Privacy**, and **App Review** for `com.stevenhay.whiskersandwings` (`0.3.0`).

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

## 2. Version Listing (iOS App → 0.3.0)

### Promotional Text (`165 / 170` chars)
```text
Bank sea-glass bubbles through 30 watercolor stages to welcome 18 sanctuary companions and read 60+ funny animal facts. Offline and ad-free on iPhone, iPad, and Mac.
```

### Description (`~2,590 / 4,000` chars)
```text
Whiskers & Wings is a watercolor animal-sanctuary bubble shooter built natively for iPhone, iPad, and Mac. Aim luminous sea-glass bubbles through bamboo groves, sunlit lofts, and blossom canopies to welcome 18 collectible companions and fill an illustrated naturalist Field Guide.

TACTILE AIMING & BIG AVALANCHE DROPS
• Live trajectory guide traces wall bounces, highlights your exact landing hex, and previews the matching cluster before you release.
• Bank-shot bonuses reward crisp wall ricochets, and a hex-ripple snap makes every hit feel grounded.
• Detach hanging overhangs to send clusters tumbling into five foraging floor baskets (50, 100, 250, 100, and 50 points).
• Chain five popping shots to charge a piercing Fireball that burns straight through Stone blockers and Frosted Ice to the ceiling.
• Master Frosted Ice, Lightning rows, Chameleon tiles, Rainbow wildcards, and Bomb blasts across a tall 11x23 hex grid.

MY SANCTUARY & 18 COLLECTIBLE COMPANIONS
• Explore three painted sanctuary worlds led by Rusty the Red Panda, Mochi the Cat, and Pip the Songbird.
• Earn 18 animal companions through playful skill goals including avalanche drops, bank shots, 3-star clears, Daily Challenge streaks, and Endless milestones.
• Visit My Sanctuary to see your collected animals in their habitats, and swap any companion beside your launcher with optional subtle perks.

ILLUSTRATED FIELD GUIDE (60+ REAL ANIMAL FACTS)
• Collect over 60 joyful, funny, scientifically accurate naturalist cards covering animal quirks, senses, courtship rituals, and surprising evolutionary links to humans.
• Learn about red panda "huff-quacks," why cats recognize their own names even when ignoring you, and how Gentoo penguins propose with smooth pebbles.

THREE MODES TO PLAY ANYTIME
• 30 Handcrafted Stages: Board clears, critter and lantern rescues, and calm shot-limit zen puzzles across Red Panda Grove, Sunlit Cat Loft, and Songbird Canopy.
• Daily Seeded Challenge: One fresh offline puzzle per calendar day with streak tracking and a featured animal fact.
• Endless Arcade: Continuous play with replayable seeds, combo multipliers, and personal best tracking.

OFFLINE, PRIVATE & ACCESSIBLE
• Runs 100% offline with all progress and streaks saved locally on your device. Every mode and companion ships inside the app, ad-free and private.
• Real-time synthesized sound effects and a whisper-soft ambient sanctuary pad tuned to each world, with independent audio and haptics controls.
• Full Apple Accessibility: VoiceOver playfield summaries, adjustable aiming, and custom actions; Differentiate Without Color naturalist emblems; Reduce Motion; Increase Contrast; Dynamic Type; Light and Dark modes; and full keyboard play on Mac.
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
Welcome to Whiskers & Wings.

• 30 Handcrafted Stages across Red Panda Grove, Sunlit Cat Loft, and Songbird Canopy, featuring Board Clear, Firefly Lantern Rescue, and Calm Zen Shot-Limit puzzles.
• My Sanctuary & 18 Collectible Companions: Unlock animals through skill milestones and bring any companion beside your launcher with optional subtle perks.
• Illustrated Field Guide: Over 60 joyful, verified naturalist facts with scientific binomials.
• Daily Seeded Challenge & Endless Arcade: 100% offline with streak tracking and replayable seeds.
• Real-time synthesized audio, ambient sanctuary pad, haptics, and full Apple Accessibility (VoiceOver, Differentiate Without Color emblems, Reduce Motion, Dynamic Type, Light & Dark modes).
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
- **Notes for App Review:**
```text
Whiskers & Wings is a 100% offline bubble shooter with no accounts, no network requests, no ads, and no in-app purchases.

To quickly inspect all three worlds (Red Panda Grove, Sunlit Cat Loft, Songbird Canopy), all 30 stages (including Firefly Lantern Rescue on Stage 2 and Zen Shot-Limit puzzles), My Sanctuary (18 companions), and the Field Guide, open Settings and toggle "Unlock All Stages" on.
```

---

## 5. TestFlight Information (TestFlight → Test Information)

### Beta App Description
```text
Whiskers & Wings is an offline watercolor animal-sanctuary bubble shooter with 30 handcrafted stages, 18 collectible companions, an illustrated 84-fact naturalist Field Guide, Daily Challenge, and Endless Arcade.
```

### What to Test (Build 1)
```text
Thanks for testing Whiskers & Wings!
• Aim feel & 1-wall bank shots across Stage 1 (Classic), Stage 2 (Firefly Lantern Rescue), and later stages.
• Tap the launcher or Swap button to swap bubbles; drag below the launcher to cancel a shot.
• Check sound effects, the optional Ambient Sanctuary Pad, and haptics in Settings.
• Explore My Sanctuary and the Field Guide (toggle "Unlock All Stages" in Settings if you want to jump ahead).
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
- **iPhone Medium Display (`1206 × 2622` px, `hasAlpha: no` — 6 screenshots):**
  - Folder: `docs/app-store/screenshots/iphone-medium/` (`01`–`06`)
- **iPhone Large / 6.9" Display (`1320 × 2868` px, `hasAlpha: no` — 6 screenshots, optional):**
  - Folder: `docs/app-store/screenshots/iphone-6.9/` (`01`–`06`)
- **iPhone Duo — Outer / Closed Display (`1398 × 2034` px, `hasAlpha: no` — 6 screenshots):**
  - Folder: `docs/app-store/screenshots/iphone-duo-outer/` (`01`–`06`)
- **iPhone Duo — Inner / Unfolded Display (`2007 × 2853` px, `hasAlpha: no` — 6 screenshots):**
  - Folder: `docs/app-store/screenshots/iphone-duo-inner/` (`01`–`06`)
- **iPad 13" Display (`2064 × 2752` px, `hasAlpha: no` — 5 screenshots):**
  - Folder: `docs/app-store/screenshots/ipad-13/` (`01`–`05`)
