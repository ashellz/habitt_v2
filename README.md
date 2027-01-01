# Habitt

<p align="center">
  <img src="docs/screenshots/01-habit-details.png" width="155" alt="Build habits that actually stick" />
  <img src="docs/screenshots/02-consistency.png" width="155" alt="See your real consistency" />
  <img src="docs/screenshots/03-themes.png" width="155" alt="Designed for any mood" />
  <img src="docs/screenshots/04-reminders.png" width="155" alt="Never miss a habit" />
  <img src="docs/screenshots/05-tracking.png" width="155" alt="Track habits your way" />
</p>

A privacy-first, local-first habit tracker for iOS and Android, built with Flutter.

**Website: [ashellz.github.io/habitt_v2](https://ashellz.github.io/habitt_v2/)**

All data lives on your device. No analytics, no accounts required. Optional encrypted backup to your own Google Drive or iCloud, a manual local backup file, or the new end-to-end encrypted **Habitt Sync** to keep your devices in sync.

---

## Available on

Website: https://ashellz.github.io/habitt_v2/

iOS (App Store): https://apps.apple.com/ba/app/habitt-private-habit-tracker/id6745617462
Android (Google Play): https://play.google.com/store/apps/details?id=com.shellz.habitt&hl=en

---

## Features

**Habit tracking (duh)**
- Track habits by completion count (amount) or time spent (duration), or just tick them as done
- Flexible schedules: daily, weekly, monthly, specific days of the week/month, or custom intervals (every X days)
- Organize habits into time-of-day categories: Morning, Afternoon, Evening, or Any Time
- Streaks, longest-streak and many other stat tracking per habit, also for the whole database of habits
- Optional habits that don't affect your perfect-day streak, every day or only on the days you choose, good when adding new habits while unsure you're gonna complete them every time
- Start a timer for your time-spent habit so you don't have to guess how much time you spent and so it autocompletes
- Pause a habit to temporarily exclud it from tracking, scheduling and streaks without deleting it (useful for injury, sickness, travel, etc.)
- Delete a habit once you don't want it anymore of course
- Import habits (and their full completion history) from HabitKit's export file, with overwrite or merge-by-name options

**Insights & stats**
- Habit strength score
- Insights (Habitt Plus): what goes well and what slips, the habit your better days go with, and one habit to focus on for two weeks
- Recommendations to increase or lower targets as you build consistency or start flopping
- Calendar heatmap view for historical completion
- Progress charts
- Streak calendar
- Habit streaks and perfect-day streaks
- Animated streak celebration dialog when you hit a new perfect-day streak milestone

**Premade templates**
Quick-start habits: wake up early, go to bed early, brush teeth, skin care, shower, drink water, gym, running, walking, nutrition, medications, studying, reading, work, research and productivity sessions.

**Reminders**
- Per-habit notifications with configurable times, weekdays and personalized texts
- Morning, Mid-day, Wrap up notifications, schedulable per day of the week
- Select from 10 notifications sounds
- Habit alarms: switch a habit's reminder to an alarm that rings until dismissed (even in silent mode on Android), made for urgent habits like medication

**Apple Health & Health Connect**
- Link a habit to steps, sleep, exercise minutes, mindful minutes or calories and progress syncs automatically
- Read-only, processed on your device, synced on app open/resume

**Home screen widgets**
- iOS and Android widgets: Streak, Streak week, Today ring and Up next
- Read-only, drawn from a snapshot the app writes on your device, tap to jump into the app

**Apple Watch & Wear OS**
- Today's habits on your wrist: check off or un-check habits, log amounts and durations, see Day complete with your streak
- The phone stays the source of truth: the watch syncs straight with your phone (WatchConnectivity / Wear OS Data Layer), no server in between

**Habitt Sync (new in 2.7)**
- Real-time sync between your devices within seconds, optional and opt-in
- End-to-end encrypted: your habits are encrypted on your device (AES-256-GCM) before upload, so neither Habitt nor Google can read them
- Sign in with Google, Apple or email, add a new device by scanning a QR code or typing a short pairing code
- A Recovery Code lets you restore your keys if you lose all your devices
- Part of Habitt Plus
- Works alongside Google Drive / iCloud backup, which stay as they are

**Appearance**
- Dark and light mode
- Design done by professional designers, no AI-slop


**Backup**
- Optional cloud backup via Google Drive or iCloud, data stays on your own account, never on our servers
- Or use Habitt Sync (above) for live, end-to-end encrypted sync between devices
- Create local backups, export/import a backup file directly on your device, no account needed
- Local AES-256-GCM encryption (PBKDF2-HMAC-SHA256, 200 000 iterations), with optional PIN protection on the encryption key

**Localization**
English, German, Spanish, Italian, French, Portuguese, Turkish, Bosnian, Simplified Chinese, Hindi

**Future features**

***Currently worked on:***
(0) Habit goals:
- Add habit amount/duration goal, improvement sheets will show until goal is reached and no more

(1) Show habit next day if missed
- For weekly, monthly and custom habit intervals, add toggle option: if habit is missed show it the next day and the next day until the next schedule. Why? You may want to eat omega 3 food every 3 days but you miss it once, instead of waiting 3 days again, just do it tomorrow

(2) Daily planner:
- Adjust time range for habits, this existed before new design, logic is there but it just needs to be added to new design

(3) More notification personalizations:
- Personalize day period notifications based on habit period completion progress, personalize premade habit template notifications more than they are now

(4) Premade habit benefits:
- Add new UI elements to match premade habits better: such as importing glasses when adding amount of water drank to Drink water habit. Also customizable button presets user can make to add +10 or +50 / +10m or +1h by one press

(5) Habits from onboarding:
- Upgrade onboarding to ask you questions and add premade habits based on your answers

Other features:
- Time counter telling you how long you're working on this habit, maybe show a strength graph over time as well
- Watch complications and tiles
- Live notifications like duolingo before habits reset if not all are completed

---

## Tech stack

| Layer | Technology |
|---|---|
| Framework | Flutter / Dart 3.7+ |
| State management | Provider (ChangeNotifier) |
| Local storage | Hive CE |
| Notifications | Awesome Notifications |
| Health data | `health` (Apple HealthKit / Health Connect, read-only) |
| Charts | fl_chart |
| Backup storage | Google Drive API, iCloud (`icloud_storage`) |
| Auth (backup & sync) | Firebase Auth (Google, Apple, email) |
| Sync backend | Firebase (Firestore, Storage, Cloud Functions), end-to-end encrypted |
| Subscriptions | RevenueCat |
| Encryption | `cryptography` package (AES-256-GCM) |
| Secure storage | flutter_secure_storage (platform keychain) |

---

## Getting started

### Prerequisites

- Flutter SDK (see [flutter.dev](https://flutter.dev/docs/get-started/install))
- Dart SDK ^3.7.0
- For iOS: Xcode + CocoaPods
- For Android: Android Studio or the Android SDK command-line tools
- Firebase project configured (for backup feature) — `lib/firebase_options.dart` must be present

### Install and run

```bash
flutter pub get
flutter run
```

### Code generation

After modifying any Hive model (`@HiveType` / `@HiveField`), localization files (`.arb`), or asset lists, regenerate the derived files:

```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

Watch mode during active development:

```bash
flutter pub run build_runner watch
```

---

## Project structure

```
lib/
├── models/          # Hive data models (Habit, Day, Category, …)
├── providers/       # ChangeNotifier state providers
├── services/        # Business logic (backup, billing, notifications, colors)
├── pages/           # Screens
│   ├── main_pages/  # Home, Habits, Calendar, Profile, Settings
│   ├── onboarding/  # First-run flow
│   └── other_pages/ # Add/edit habit, backup, notifications, paywall, …
├── widgets/         # UI components organized by feature
├── util/            # Helpers and utilities
├── l10n/            # ARB localization files
└── generated/       # Auto-generated assets and l10n — do not edit
```

### Provider dependency order

```
StatsProvider
    └── HabitProvider ◄──► HabitStatsProvider
            └── CategoryProvider
                    └── BackupProvider
```

---

## Common commands

```bash
# Analyze / lint
flutter analyze

# Run tests
flutter test

# Run a single test file
flutter test test/services/habit_strength_insight_text_service_test.dart

# Build
flutter build apk --release   # Android
flutter build ios --release    # iOS
flutter build web              # Web
```

---

## Platform notes

| Platform | Details |
|---|---|
| Android | Min SDK 26, Target SDK 36, Compile SDK 36, Gradle 9.5.0, AGP 9.3.1, Kotlin 2.4.20 |
| iOS | Deployment target iOS 15.6+, CocoaPods |
| Web | Supported; splash screen disabled |

Android release builds require a keystore referenced in `android/app/build.gradle.kts`.

---

## Auto-generated files

Do not edit these directly — they are overwritten by `build_runner`:

- `lib/hive/hive_adapters.g.dart`
- `lib/hive/hive_registrar.g.dart`
- `lib/generated/` (entire directory)
- Any `*.g.dart` file

---

## AI usage

This project has been worked on since 2024, well before AI coding became good. The project structure, design, and app logic are all done by me (Shellz), not generated from scratch by AI. This is not a vibecoded app.

Claude is now used throughout this project only as a helper, not being the one doing everything. The focus areas are:

- **Repetitive tasks** — translating to othe rlanguages, widget extracting
- **Quick bug fixes** — investigating and fixing bugs faster than doing it manually because it can spot clear issues faster
- **Feature planning** — talking through design decisions, tradeoffs, and implementation approaches before writing any code

All AI-generated code is and will always be reviewed and tested by me before being shipped.

---

## License

This project is licensed under the **[Business Source License 1.1](LICENSE)** (BSL 1.1).

- **Non-production use** (personal projects, study, experimentation) is freely permitted.
- **Production use** requires a commercial license from the licensor.
- On **2030-05-26** the license automatically converts to the **MIT License**, at which point the code becomes fully open source.

---

## Legal

| Document | Link |
|---|---|
| Privacy Policy | [ashellz.github.io/habitt_v2/privacy](https://ashellz.github.io/habitt_v2/privacy) |
| Terms of Service | [ashellz.github.io/habitt_v2/tos](https://ashellz.github.io/habitt_v2/tos) |

**Privacy at a glance:** Habitt does not collect your habit data. Everything stays on your device. If you enable Google Drive backup or Habitt Sync, data is encrypted on-device before transfer — we cannot read it. No analytics, no ads. See the full [Privacy Policy](https://ashellz.github.io/habitt_v2/privacy) for details.

**Terms at a glance:** You own your data; we own the app code. Habitt is free to use; Habitt Plus is an optional paid upgrade that adds Habitt Sync and Insights. The app is provided "as is" — always maintain your own backups. See the full [Terms of Service](https://ashellz.github.io/habitt_v2/tos) for details.

For inquiries: [ibrsboy32@proton.me](mailto:ibrsboy32@proton.me)
