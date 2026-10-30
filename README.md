# BrainLoop

**Play • Think • Compete • Collect**

An offline-first Flutter source project. A guest can start immediately, play 24 locally generated games, collect XP and coins, complete missions and daily challenges, and buy/equip cosmetic items. There are five primary destinations on mobile and an adaptive navigation rail on larger screens. No API call is made at launch or during core play.

## Build on a development computer

Install Flutter stable with Dart 3.9 or newer, Android SDK and, for desktop, the platform's native toolchain. The existing Android/iOS/macOS/Windows runners are included. Run in this directory:

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart format --set-exit-if-changed .
flutter analyze
flutter test
flutter build apk --debug
flutter run -d android
```

On Windows, `powershell -ExecutionPolicy Bypass -File tool/bootstrap.ps1` performs checks. For Windows desktop, use `flutter run -d windows`. Generate Drift's `database.g.dart` locally; it is intentionally generated rather than handwritten. Android retains package `com.brainloop.app`, min SDK 24 and Java 17. Release signing requires your own key and configuration; do not publish the included development icon. The platform runners already exist, so do not regenerate the application.

## What works in phase 1

- Guest onboarding, 21 locale choices, local profile, name, avatar/character, system/light/dark appearance, accessibility preferences.
- 24 games with distinct generated questions and interaction types: multiple choice, visual grids, ordered taps, card matching, sequence recall, typed answers, reaction timing, and code deduction. Five difficulty levels influence content. Modes are per-game metadata.
- SQLite persistence through Drift: wallet ledger, game history, records, missions, 100 achievement definitions, streak with freeze, deterministic daily challenge, activity calendar, inventory, settings, announcement cache/receipts and unsynced event queue. Schema v5 migrates v1–v4 without clearing progress.
- Home checks cached announcements after its first frame and presents at most one automatically per launch. The modal and center support priority, date, locale, platform, app version, audience, image, action, show limits, and durable seen/read/dismissed/suppressed state. An offline launch has no announcement network dependency.
- 20 character definitions, 52 avatars, 24 color themes, 30 effect definitions, frames and badges. Coins/diamonds buy eligible cosmetics locally; purchases and balances are atomic.
- Responsive bottom navigation/rail, keyboard navigation shortcuts, local statistics and personal records.

## Deliberate limits and release gates

The Flutter SDK obtained earlier in the continuation was lost when the transient workspace rolled back. A later `flutter pub get` attempt timed out on package retrieval; the current environment has no Dart executable or complete pub cache. **`flutter analyze`, `flutter test`, application launch, Android/Windows builds, device QA and Flutter performance profiling are not verified.** The generated Drift file and valid lockfile require successful package resolution. This remains source work, not a verified store-ready binary.

No sample announcements appear in release. To inspect the local demo in a debug build, add `--dart-define=BRAINLOOP_DEMO_ANNOUNCEMENT=true` to `flutter run`. Set `BRAINLOOP_APP_VERSION` to the shipped version (default `0.1.0`) when building a release so announcement version targeting stays accurate. The debug demo requires no server. Reward announcements cannot credit the wallet through this client: `claimReward` returns false until a verified PHP adapter exists.

The current dictionaries only cover English; word games hide themselves in other languages. Common navigation and onboarding labels are translated for 21 locales; secondary copy falls back to English pending review. Characters have lightweight vector silhouettes and equipped effects provide a small gameplay response; bespoke animation, richer effects, sound assets and accessibility audits remain. Music, online ads, Google sign-in, global leaderboards, cloud backup and real-money purchases are unavailable in this restored checkpoint. Ad rewards are never granted without verification. Store policies, privacy review, monetization setup and assets need separate release work.

## Architecture

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). The local database is the normal source of truth. UI reads Riverpod state; actions go through `LocalRepository`. `OfflineServices` implements future service contracts without network calls. The local event queue can later be sent to `POST /api/sync/events` with idempotent IDs. A PHP backend should verify competitive scores, receipts and ad grants independently; local currency on modified devices cannot be treated as trusted.

## Offline smoke test on a device

1. Enable airplane mode before first launch.
2. Choose language and character; play several games and complete a daily challenge.
3. Claim a mission, buy and equip a cosmetic, change theme and name.
4. Force-stop the app and relaunch. Confirm balances, ledger, scores, inventory, theme, streak and language persist.
5. Repeat at phone and desktop widths, including RTL and reduced motion settings.

## 2026-10-30 UI / Ads / Auth continuation

This is a continuation of the original schema-v5 offline-first application, not a rewrite.
Screens are now based on reusable `BrainStyle`, `BrainArtwork`, and
`CollectibleArtwork` primitives. The original game/reward/shop/announcement
repositories and saved identifiers remain the source of truth.

Online integrations are optional. Google account linking is not a backup; no
backend sync exists yet. All rewards from rewarded ads are recorded in SQLite
only after the SDK's earned callback. Offline gameplay never waits for an ad.

For Android Google Mobile Ads app ID, supply `BRAINLOOP_ADMOB_APP_ID` as a Gradle
process environment variable. Debug uses Google's sample ad unit IDs even if
production IDs have been configured. Production ad units are supplied at build
time using `--dart-define=BRAINLOOP_REWARDED_UNIT=...` and
`--dart-define=BRAINLOOP_INTERSTITIAL_UNIT=...`. The app will not load
production ads if these are unset. Replace the iOS sample AdMob App ID before
publishing. Configure Google OAuth/SHA and optional
`--dart-define=BRAINLOOP_GOOGLE_SERVER_CLIENT_ID=...` for sign-in.

**The current host has no Flutter/Dart binaries:** dependency resolution,
Drift code generation, Dart formatting, analysis, widget tests and native builds
were attempted but could not run. See `WORK_CHECKPOINT.md` for exact limits.
