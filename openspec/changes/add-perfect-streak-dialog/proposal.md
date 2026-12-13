## Why

The app already tracks a "perfect days streak" (consecutive days where every required habit is completed), but nothing celebrates it. A lightweight, well-timed congratulations dialog reinforces consistency at the moment the streak grows — without nagging the user every time the number changes.

## What Changes

- Add a celebration dialog that tells the user they are doing well and shows their current perfect-days streak.
- Show it **only when the streak increases to a value not previously celebrated**, and **at most once per day**.
- Fire on **every increment** (including streak = 1), matching the existing perfect-days widget which already renders at streak ≥ 1.
- Evaluate the trigger at three moments: app launch (`home_page.initState`), app resume (`didChangeAppLifecycleState(resumed)`), and immediately after a past-day completion bumps the streak.
- Force a `refreshPerfectStreak()` before reading the value at the launch/resume hooks so the decision is never made on a stale (queued-but-not-yet-recomputed) value.
- Persist dedup state **locally** in `SharedPreferences` via two keys: `celebratedPerfectStreak` (int) and `streakDialogShownDate` (date).
- Add a **"Streak celebration"** toggle in Preferences settings, ON by default; turning it off prevents the dialog from ever being shown.
- The cloud/backup sync system and the habit-strength insight sheets are **explicitly out of scope** — no changes to either.

## Capabilities

### New Capabilities
- `perfect-streak-celebration`: Deciding when to show the perfect-days streak celebration dialog (increase-only, once-per-day, local dedup) and the hook points that evaluate the trigger.

### Modified Capabilities
<!-- None. No existing spec's requirements change. -->

## Impact

- **New code:** a celebration trigger/evaluator (e.g. `lib/util/`), a celebration dialog widget, and a `SharedPreferences`-backed dedup store.
- **Touched code:** `lib/pages/home_page.dart` (init + resume hooks), the past-day completion path in `lib/providers/habit_provider.dart` (`_refreshPerfectStreakForDayIfNeeded`), `lib/providers/preferences_provider.dart` + `lib/widgets/settings/preferences_settings.dart` (new toggle). Reads `StatsProvider.refreshPerfectStreak()` / `perfectDaysStreak`.
- **No impact:** backup/sync (`BackupProvider`, delta system, `docs/backup_system.md`) and the insight sheet flow (`lib/util/insight_sheet_flow.dart`) are untouched.
- **Storage:** two new local `SharedPreferences` keys; not synced.
