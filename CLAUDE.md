# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**Habitt v2** is a privacy-first, local-first habit tracking Flutter app (iOS, Android, web, desktop). All habit data is stored on-device via Hive; Google Drive and iCloud backup are opt-in and client-side encrypted, and a manual local (on-device file) backup/restore option is also available. Optional Habitt Sync (end-to-end encrypted, our own Firebase backend, part of Habitt Plus) is the only feature that stores data on our servers, and only with an account. No analytics.

- **App ID:** `com.shellz.habitt`
- **Version:** 2.3.0+84
- **Dart SDK:** ^3.7.0

## Release Checklist

Before any new update is pushed out (TestFlight, Play, a store release), check everything that changed since the last release against this list, and include the updates in the same release.

1. **Changelog (every release, no exceptions).** Write new What's New text in every locale:
   - iOS: `ios/fastlane/metadata/<locale>/release_notes.txt`
   - Android: `android/fastlane/metadata/android/<locale>/changelogs/<versionCode>.txt` (new file for the new build number)
2. **A new feature worth mentioning** also updates:
   - the website (`website/`)
   - `README.md`
   - the store descriptions: `ios/fastlane/metadata/<locale>/description.txt` and `android/fastlane/metadata/android/<locale>/full_description.txt`
3. **A change that affects privacy or terms** (data collected, stored or sent, permissions, third parties, accounts, payments) updates `privacy.md` and/or `tos.md`, including their "Last Updated" date.
4. **Anything else that is no longer accurate** gets fixed too. None of the texts above may contradict what the app does, even if the change is not a new feature: also check the short description, subtitle, promotional text and keywords, `delete-account.md` and the Project Overview in this file.

Keep every locale in step with the English text.

## Build Flags

Do not use `--dart-define` flags until the user tells you to. This applies to `flutter run`, `build` and `test`, build scripts and CI config. The defaults in `lib/config/feature_flags.dart` are what every build ships with, so a new feature that should be in the app is on by default there.

## Common Commands

```bash
# Install dependencies
flutter pub get

# Run the app
flutter run

# Code generation (Hive adapters, localization, assets) — run after model changes
flutter pub run build_runner build --delete-conflicting-outputs

# Watch mode for code generation during development
flutter pub run build_runner watch

# Analyze / lint
flutter analyze

# Run all tests
flutter test

# Run a single test file
flutter test test/services/goal_check_in_analyzer_test.dart

# Build
flutter build apk --release      # Android
flutter build ios --release       # iOS
flutter build web                 # Web
```

## Architecture

### State Management — Provider

All global state lives in 19 `ChangeNotifier`-based providers in `lib/providers/`. They are wired up in `main.dart` using `ChangeNotifierProvider` and `ChangeNotifierProxyProvider`.

**Dependency order (top = no dependencies):**
```
StatsProvider
    └─> HabitProvider <──> HabitStatsProvider
            └─> CategoryProvider
                    └─> BackupProvider <── ProfileProvider (name and photo), HabittSyncProvider, SyncDevicesProvider
```

Other providers (ThemeProvider, LanguageProvider, ColorProvider, CalendarProvider, PreferencesProvider, NotificationsProvider, StateProvider, SupportProvider) are independent; TimerProvider, HealthProvider and InsightsProvider read from HabitProvider one-way.

### Data Layer — Hive

Models in `lib/models/` are Hive objects. Generated adapters live in `lib/hive/hive_adapters.g.dart` and `lib/hive/hive_registrar.g.dart` — never edit these manually.

- **Box `habits`** — stores `Habit` objects
- **Box `days`** — stores `Day` objects

After modifying any `@HiveType` / `@HiveField` annotated model, regenerate with `build_runner build`.

### Key Directories

| Path | Purpose |
|------|---------|
| `lib/models/` | Hive data models (Habit, Day, Category, etc.) |
| `lib/providers/` | ChangeNotifier state providers |
| `lib/services/` | Business logic (backup, billing, notifications, colors) |
| `lib/pages/` | Screens/pages (home, main tabs, onboarding, other pages) |
| `lib/widgets/` | UI components, organized by feature |
| `lib/util/` | Utility functions and helpers |
| `lib/l10n/` | ARB localization files |
| `lib/generated/` | Auto-generated assets and l10n code — do not edit |
| `test/` | Unit tests with `test/fixtures/` for test data factories |
| `website/` | Static landing page deployed to GitHub Pages (see `website/README.md`) |

### Localization

Configured via `l10n.yaml`. ARB files are in `lib/l10n/`. Localized strings are accessed through the generated `AppLocalizations` class. After adding/modifying ARB entries, run `flutter gen-l10n` or `build_runner build`. Translate with the `arb-translate` skill, never by hand.

**Button text rule:** text for a button (dialog actions, CTAs) must be short, usually one verb ("Update", not "Update Habitt"; "Aktualisieren" not "Habitt aktualisieren"). German, French, Spanish, Portuguese and Bosnian run 30-50 % longer than English and get cut off with an ellipsis in half-width buttons, so shorten the English first and check the longest locale fits. Put "button label" in the key's `@key` description so translators shorten it too.

### Backup & Sync System

The backup/sync system (Google Drive and iCloud cloud backends, plus local file export/import and PIN-protected key wrapping) is documented in full at [`docs/backup_system.md`](docs/backup_system.md). Read it before touching any backup, sync, encryption, or cloud storage integration code.

**Maintenance rule:** Any change to the backup system must also update `docs/backup_system.md`.

### Habitt Sync (real-time sync)

Optional end-to-end encrypted real-time sync between a user's devices through Firebase (Firestore, Storage, Cloud Functions in `europe-west1`), behind `kHabittSyncEnabled`. Key bundle, Recovery Code, QR/code pairing, the sync engine (`lib/services/habitt_sync/`, `backup_provider_habitt_sync.dart`), server rules and access (Habitt Plus, `config/sync.freeUntil` for who synced before Plus) are documented in full at [`docs/realtime_sync.md`](docs/realtime_sync.md); decisions are in `openspec/changes/add-habitt-sync/design.md`. Read it before touching Habitt Sync, `firestore.rules`, `storage.rules` or `functions/`.

**Maintenance rule:** Any change to Habitt Sync must also update `docs/realtime_sync.md`.

### Habitt Plus (paid tier)

One paid tier (monthly, yearly, lifetime through RevenueCat, entitlement `plus`) unlocks Habitt Sync, all themes but Habitt green, the numbered notification sounds and Insights. Gate a feature with `if (!await openPaywall(context, PaywallReason.x)) return;`. The products, the paywall (last onboarding step, then only on a tap), the server's access check (`functions/src/access.ts`) and the store setup are documented in full at [`docs/habitt_plus.md`](docs/habitt_plus.md). Read it before touching `BillingService`, the paywall or anything that is locked.

**Maintenance rule:** Any change to what Plus includes, the paywall, billing or the access check must also update `docs/habitt_plus.md`.

### Notification Sounds

Selectable stock notification sounds (global default + per-habit override) are implemented via one channel per sound. To add a new sound or understand the system, see [`docs/notification_sounds.md`](docs/notification_sounds.md).

### Habit Alarms

Habits can be set to "alarm" instead of a normal notification (rings until dismissed). Documented at [`docs/habit_alarms.md`](docs/habit_alarms.md).

### Schedule → Reminder Prompt

Setting an exact time / time range in the habit sheet offers to move the habit's reminder to match (editor state only, offsets that would cross midnight aren't offered). Documented at [`docs/schedule_reminder.md`](docs/schedule_reminder.md).

### Support Asks

Where and how often the app asks for support (main-page banner, streak milestone card, support sheet, review prompt), the shared daily ask budget, the "I already donated" flag and all their local state are documented in full at [`docs/support_asks.md`](docs/support_asks.md). Read it before touching `SupportProvider`, `AskBudget`, `runStreakMoment` or any support surface.

**Maintenance rule:** Any change to the support asks, their timing or their state keys must also update `docs/support_asks.md`.

### Design

How the app looks and why (principles, colours and what they mean, type, spacing, components, charts, empty and locked states, motion, wording) is documented in full at [`docs/design.md`](docs/design.md). Read it before designing, mocking up or building any UI.

**Maintenance rule:** Any change to the shared look (colours, type, spacing, a shared widget) must also update `docs/design.md`.

### Themes

Accent themes (Habitt green, plus five more that need Habitt Plus) are layered on `ColorProvider`: a theme swaps only the accent, neutrals and semantic colours stay fixed. The catalog, brand guardrails, accent-following SVGs and how to add a theme are documented in full at [`docs/themes.md`](docs/themes.md). Read it before touching `ThemeCatalog`, `ColorProvider`'s theme code or `AccentSvg`.

**Maintenance rule:** Any change to how themes work, the catalog or the guardrails must also update `docs/themes.md`.

### Health Sync

Habits can optionally sync progress from Apple Health / Google Health Connect (steps, sleep, exercise minutes, mindful minutes, calories), read-only, on app open/resume. Documented in full at [`docs/health_sync.md`](docs/health_sync.md). Read it before touching `HealthService`, `HealthProvider`, or `Habit.healthMetric`.

**Maintenance rule:** Any change to Health sync must also update `docs/health_sync.md`.

### Goal Check-in

Goal suggestions come from what was actually logged: once a week one sheet lists every lower/raise suggestion (`GoalCheckInAnalyzer`, `GoalCheckInFlow`), and in the evening (20:25, notification + in-app sheet) a habit that is behind can get a lighter goal for today only (`Habit.dayGoal`, `LighterDayPolicy`), 2 per habit per week, always offered when its streak ends tonight. Today's progress reads `effectiveAmount` / `effectiveDuration`; stats keep the usual goal. Documented in full at [`docs/goal_check_in.md`](docs/goal_check_in.md). Read it before touching the analyzer, the lighter-day policy, `Habit.dayGoal`, the check-in sheets or their notification.

**Maintenance rule:** Any change to the goal check-in rules, the lighter-day goal, their timing or their state keys must also update `docs/goal_check_in.md`.

### Advanced Stats (Insights)

What goes well and what slips, the habit that goes with better days, a two-week focus with a reminder after a miss (both behind `kWeeklyFocusEnabled`, on by default), habit connections, monthly/yearly recaps and a forecast, part of Habitt Plus, behind `kAdvancedStatsEnabled` (on by default; `--dart-define=ADVANCED_STATS=false` turns it off, and `--dart-define=PREVIEW_PLUS=true` previews the unlocked version in non-release builds). Everything is calculated on the device from the stored days by pure analyzers in `lib/services/insights/` and cached by `InsightsProvider`; only the user's own choices are stored, and synced with the habits (`DecisionStore`, see [`docs/backup_system.md`](docs/backup_system.md)). The rules, thresholds and the simulations behind them are documented in full at [`docs/advanced_stats.md`](docs/advanced_stats.md). Read it before touching Insights, its entry points or its thresholds.

**Maintenance rule:** Any change to the insights rules, thresholds, entry points, access or local state must also update `docs/advanced_stats.md`.

### Home Screen Widgets

iOS/Android home screen widgets (Streak, Streak week, Today ring, Up next) draw a JSON "widget snapshot" the app precomputes (`WidgetSnapshotBuilder`, written by `WidgetSnapshotService` through `home_widget`); widget taps go through `WidgetLaunchHandler`. Up next's checks (iOS 17+, Android) complete / un-complete habits in place: they queue `WatchAction`s into the watch apps' pipeline and draw them through `WatchOverlay.applyForWidgets` until acked. Documented in full at [`docs/home_widgets.md`](docs/home_widgets.md). Read it before touching the snapshot, the widget services, `habit_progress.dart` or the native widget code.

**Maintenance rule:** Any change to the widgets, the snapshot fields or when it is written must also update `docs/home_widgets.md`.

### Watch Apps (Apple Watch, Wear OS)

Two small native watch apps show today's habits to complete, un-complete or log: watchOS (`ios/HabittWatch`, SwiftUI) and Wear OS (`android/wear`, Compose for Wear OS, sharing the Kotlin snapshot model in `android/habitt-core` with the widgets). Both draw the widget snapshot the phone pushes (WatchConnectivity / Wear OS Data Layer) and send the same absolute actions back, which the phone queues natively (`WatchBridge.swift` / `WearBridge.kt`) and applies through `HabitProvider.applyWatchAction` (`WatchSyncService`). The phone stays the source of truth. Documented in full at [`docs/watch_app.md`](docs/watch_app.md). Read it before touching either watch app, the bridges, `WatchSyncService`, the snapshot's watch fields or `applyWatchAction`.

**Maintenance rule:** Any change to the watch app, its protocol (snapshot fields, actions, versions) or when actions are applied must also update `docs/watch_app.md`.

### Third-Party Integrations

- **RevenueCat** (`purchases_flutter`) — in-app purchases of Habitt Plus (see above)
- **Firebase Auth + Google Sign-In** — optional account for Google Drive backup
- **Google Drive APIs** — optional encrypted backup/restore
- **iCloud** (`icloud_storage`) — optional encrypted backup/restore (iOS only), key synced via iCloud Keychain
- **Awesome Notifications** — local push notification scheduling
- **`health`** — read-only Apple HealthKit / Google Health Connect access for habit progress sync (see Health Sync above)
- **`home_widget`** — shares the widget snapshot with the native home screen widgets and reports widget taps (see Home Screen Widgets above)
- **Wear OS Data Layer** (`play-services-wearable`, native) — phone ↔ Wear OS watch sync (see Watch Apps above)

## Code Generation

The following files are auto-generated and must not be edited directly:
- `lib/hive/hive_adapters.g.dart`
- `lib/hive/hive_registrar.g.dart`
- `lib/generated/` (entire directory)
- Any `*.g.dart` file

## Platform Notes

- **Android:** Min SDK 26 (Wear OS app 30), Target SDK 36, Compile SDK 37 (required by `connect-client` 1.2.0-alpha06), Gradle 9.5.0, Android Gradle Plugin 9.3.1, Kotlin 2.4.20 (the versions in the Flutter 3.50 template; Flutter 3.50.4 refuses to build below Gradle 9.3.1, AGP 9.1.1 or Kotlin 2.4.10)
- **iOS:** Deployment target iOS 15.6+, CocoaPods for native deps
- Firebase configured per-platform in `lib/firebase_options.dart`
- Android signing keys are referenced in `android/app/build.gradle.kts` — keystore files must be present locally for release builds
