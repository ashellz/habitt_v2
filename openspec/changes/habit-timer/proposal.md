## Why

Duration habits are logged after the fact, which requires the user to remember and estimate how long they spent. A built-in timer lets users start a focus session for a duration habit, keeps time accurately across backgrounding and app kill, and banks the elapsed time into the habit's progress automatically — keeping them focused on the task while the app tracks it for them.

## What Changes

- Tapping a **duration** habit's progress control opens a `TimerDialog` (already designed) instead of the Log Progress dialog directly. The dialog gains working start / pause / resume / stop logic.
- A single **globally-active** timer is allowed at a time. Starting a timer for a second habit prompts to stop the first.
- Timer state is tracked in a new device-local, non-synced store that survives backgrounding and app kill, with elapsed time computed from a wall-clock start timestamp (not a running Dart timer).
- Elapsed time is bound to the **day the timer started** (`dayKey` at start), so a session that crosses midnight counts toward the day it began.
- Progress is reflected **live** in the habit's progress circle by reading the in-memory timer, while `durationCompleted` is **persisted only at boundaries** (pause / stop / complete / background) to avoid per-second database writes.
- The timer counts up from 0 through the target and **into overtime**, with an Apple-fitness-style overlapping ring (accent color + shadow at the leading tip) once it laps the target.
- "Complete habit" fills progress to the target (if below) and pauses the timer; once complete the button is hidden while timer controls remain for overtime.
- "Log progress" (manual entry) is disabled while the timer is running, with a hint to pause first; on manual save while paused, the timer baseline resets so resume continues from the edited value.
- A small **timer status widget** appears on `main_page` above the habit list while a timer is running or paused (tap opens the dialog, stop hides it, pause keeps it).
- Guards: the habit primary action / progress control is disabled for paused or deleted habits with a hint; the TimerDialog only opens for **today's** habit (past days go straight to Log Progress).
- On cold start with a persisted running timer, prompt the user to keep or discard it, showing where the timer stands (including if it elapsed long ago), with a sanity cap on absurd elapsed times.

## Capabilities

### New Capabilities
- `habit-timer`: The timer lifecycle (start/pause/resume/stop), single-active-timer rule, wall-clock elapsed computation across background/kill/clock-changes, dayKey-at-start binding, live-reflect vs. boundary-persist, overtime ring, complete/log-progress interactions, and paused/deleted/past-day guards.
- `timer-status-widget`: The main-page timer status widget shown while a timer is active or paused.

### Modified Capabilities
- None. (Depends on `duration-seconds-migration` having landed; that change owns the seconds storage requirements this feature relies on.)

## Impact

- **Depends on:** `duration-seconds-migration` (seconds storage must be live first).
- **New:** `TimerProvider` (`lib/providers/`), device-local timer persistence (small Hive box or SharedPreferences, excluded from backup/sync), wired into `main.dart` providers.
- **UI:** `lib/widgets/dialogs/timer_dialog.dart` (logic + overtime ring), `lib/widgets/main_page/habits/habit_widget/new_habit_progress.dart` (live reflect + guards), `lib/widgets/habit_details/habit_primary_action_button.dart` (paused/deleted guard), a new timer status widget under `lib/widgets/main_page/`.
- **Providers:** `HabitProvider` boundary-flush of `durationCompleted`; app-lifecycle hooks in `main.dart` / `home_page.dart` for background-persist and resume-recompute.
- **Localization:** new ARB strings (timer states, hints, keep/discard dialog) at the bottom of the ARB files.
- **Explicitly out of scope:** iOS Live Activities / Dynamic Island and Android foreground-service notifications (deferred to a later change).
