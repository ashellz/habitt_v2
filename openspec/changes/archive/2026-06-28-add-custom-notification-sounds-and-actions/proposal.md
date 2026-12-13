## Why

Today every Habitt notification uses the system default sound on a single `basic_channel`, and tapping a notification only opens the app — it does nothing useful and offers no quick action. Users have asked to (1) give the app its own notification sound, globally and optionally per-habit, and (2) act on a habit reminder directly from the notification (mark it complete, or jump straight to the habit). Both make reminders feel intentional and reduce friction in the core "remind → do" loop.

## What Changes

- Bundle a curated set of stock notification sounds (the 10 MP3s already in `assets/sound/`), renamed to stable, human-identifiable keys, and ship them as Android `res/raw` + iOS bundle resources.
- Register **one notification channel per stock sound** at app init (the only reliable way to vary sound on Android, where sound is fixed to the channel).
- Add a **global notification sound** setting (app-wide default) and an optional **per-habit sound override** (`null` = inherit global).
- Add placeholder selection UI: a global sound picker in notification settings, and a per-habit sound picker in habit details. Both include an **in-app preview player** so users can hear a sound before choosing (the channel can't preview).
- Route habit-notification taps to that habit's details page via a new **global navigator key** (the `habit_id` payload already exists). Handle cold-start taps.
- Add a **"Complete" action button** to habit notifications using a deferred queue: the background isolate records a pending completion (habit id + date) to local storage; on next app resume the queue is drained through the real `completeHabit` logic so streaks/stats stay correct.
- Exclude user-imported custom sounds (deferred; stock-only for this change).
- Add developer documentation explaining how to add a new notification sound in future.

## Capabilities

### New Capabilities
- `notification-sounds`: selectable stock notification sounds with an app-wide global default and an optional per-habit override, delivered via channel-per-sound, plus in-app preview.
- `notification-interactions`: tapping a habit notification routes to its details page; a "Complete" action button completes the habit via a deferred, resume-drained queue.

### Modified Capabilities
<!-- None. habit-notification-scheduling (weekday scoping) is unaffected; sound channel selection and action buttons are additive to the existing scheduling pipeline. -->

## Impact

- **Models:** `Habit` gains a `soundKey` field → regenerate Hive adapters (`hive_adapters.g.dart`, `hive_registrar.g.dart`).
- **Providers:** `NotificationsProvider` gains a global `soundKey` setting; resume-drain hook needed (likely `main.dart` lifecycle + `HabitProvider`).
- **Services:** `notification_service.dart` resolves `channelKey` from habit/global sound, attaches action buttons + payload; new pending-completion queue service; new global navigator key.
- **App init:** `main.dart` registers per-sound channels, sets `setListeners()` for taps/actions, handles `getInitialNotificationAction()`, adds `navigatorKey` to `MaterialApp`.
- **Assets/native:** `assets/sound/*.mp3` (renamed) referenced in `pubspec.yaml`; copies added to `android/app/src/main/res/raw/` and the iOS Xcode bundle (manual, by maintainer).
- **UI:** notification settings page (global picker), habit details (per-habit picker), shared sound-picker + preview widget.
- **Localization:** new ARB keys for sound display names and picker labels (appended to bottom).
- **Docs:** new "Adding a notification sound" developer guide.
