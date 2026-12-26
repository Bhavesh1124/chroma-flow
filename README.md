# CHROMA FLOW

*Sort the Colors. Find the Flow.*

A polished, offline-first portrait (9:16) Android color-sorting conveyor puzzle game built with Flutter, Dart, and native Android `SoundPool`/`MediaPlayer`/`Vibrator` bridges.

## Key Features
- **30 handcrafted, BFS-verified levels** across 6 progressive bands:
  - Levels 1–5: Basics & interactive tutorials (2–3 colors)
  - Levels 6–10: 4 colors, limited capacities, multi-switch planning
  - Levels 11–15: Blocked paths / obstacles
  - Levels 16–20: Locked containers with prerequisite dependencies
  - Levels 21–25: Rainbow wildcard balls & frozen balls
  - Levels 26–30: Combined mastery challenges
- **Smart Switch Lookahead & Chute Reservation**: Prevents frustrating dead-end traps and overcrowded exit chutes.
- **Limited Hints & Monetization-Ready Layer**:
  - Starts with 5 free hints.
  - Earn +1 free hint on Daily Puzzle completion and every 5th level (5, 10, 15, 20, 25, 30).
  - Clean `MonetizationService` interface (`lib/services/monetization_service.dart`) and `MonetizationConfig` (`lib/services/monetization_config.dart`) ready for Google AdMob (rewarded ads, capped optional interstitials) and Google Play Billing (`chromaflow_remove_ads`, `chromaflow_hints_5`, `chromaflow_hints_20`, `chromaflow_unlock_themes`).
- **3 Unlockable Themes**: Pastel World (default), Ocean World (20 stars), Candy World (45 stars).
- **Daily Puzzle**: Deterministic date-seeded offline challenge with completion badge.
- **Accessibility & Settings**: SFX, Music, Vibration, Reduced Animations, Color Accessibility geometric glyphs, Reset Progress with confirmation dialog.
- **Procedural Original Audio**: 9 generated WAV files (`assets/audio/`) via `tools/generate_audio.py` — zero copyrighted external audio.
- **100% Offline Persistence**: Atomic JSON save file (`chroma_flow_save.json`) with mid-level resume snapshot.

## Commands

```bash
# Regenerate procedural WAV audio
python3 tools/generate_audio.py

# Regenerate level JSON
python3 tools/generate_levels.py

# Run all unit tests + 30-level BFS solvability verification
flutter test --reporter expanded

# Build debug APK
flutter build apk --debug

# Build release AAB
flutter build appbundle --release
```

## Production Play Store Signing (AAB)
To sign release App Bundles with your upload keystore, create `android/key.properties`:

```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=upload
storeFile=/path/to/upload-keystore.jks
```

`android/app/build.gradle.kts` automatically picks up `android/key.properties` when present (and falls back to the debug key for local/CI builds).

## Connecting Live Monetization
1. Replace the placeholder AdMob unit IDs in `lib/services/monetization_config.dart`.
2. Flip `MonetizationConfig.adsEnabled = true` when ready.
3. Implement `MonetizationService` with `google_mobile_ads` and `in_app_purchase` and pass it into `GameManager` in `lib/main.dart`.
