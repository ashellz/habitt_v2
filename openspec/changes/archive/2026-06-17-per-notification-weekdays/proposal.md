## Why

Users want to be reminded of a habit on different days than the habit's own schedule — most commonly to fire reminders at one time on weekdays and a different time (or not at all) on weekends. Today every notification time fires on every day the habit appears, with no way to scope a reminder to specific weekdays.

## What Changes

- Add a per-notification-time weekday set to the data model so each reminder can fire on its own subset of weekdays (e.g. a 07:00 reminder Mon–Fri and a 10:00 reminder Sat–Sun on the same habit).
- In the notification time dialog (`isHabit == true`), add a "Follow habit schedule" toggle, ON by default. Turning it OFF animates in the existing weekday selector (all days preselected, minimum one day required to save).
- Notification firing becomes the intersection of the habit's schedule and the reminder's selected weekdays.
- For **weekly habits fixed to specific days**, grey out non-scheduled weekdays in the selector and show an explanatory tip. For monthly / flexible-monthly / custom / flexible-weekly habits, show a generic tip (shown for every non-daily habit).
- The notification row label shows the localized initials of the selected weekdays (comma-separated) instead of the generic "Time" label when the reminder is restricted.
- Backward compatible: existing reminders have no weekday set (= follow schedule) and behave exactly as before.

## Capabilities

### New Capabilities
- `habit-notification-scheduling`: Per-notification-time weekday scoping — how a habit reminder's selectable days are chosen, how they intersect with the habit schedule, how they are presented, persisted, and synced.

### Modified Capabilities
<!-- None: no existing spec covers notification scheduling behavior. -->

## Impact

- **Models**: `HabitNotificationTime` gains a `days` field (`List<int>`, empty = follow schedule). `Habit._sameNotificationList`, `toMap`/`fromMap`, and `copy` must include `days` or day-only edits are dropped on sync.
- **Hive**: `HabitNotificationTime` is serialized into the Hive-stored `Habit`; adapter regeneration via `build_runner` required. Old data deserializes to empty `days`.
- **Scheduling**: `NotificationService._scheduleHabitNotifications` adds a weekday gate alongside the existing `appearsOnDay` check.
- **UI**: `showNotificationTimeDialog` (toggle + animated weekday selector + tip), `NotificationTimeRow` (label shows day initials), reuse of `SelectableWeekdays` (already has an `isNotification` flag).
- **Localization**: new ARB keys for the toggle label and the two tip variants (added at bottom of ARB files).
