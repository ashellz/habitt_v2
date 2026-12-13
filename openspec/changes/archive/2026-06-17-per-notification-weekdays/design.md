## Context

`HabitNotificationTime` (`lib/models/habit_notification_time.dart`) is a plain serializable model stored inside the Hive-persisted `Habit`. Notifications are scheduled in `NotificationService._scheduleHabitNotifications` (`lib/services/notification_service.dart`), which already iterates day-by-day over a 7-day horizon and gates each day through `appearsOnDay(habit, day)` (`HabitProvider._appearsOnDay`, `habit_provider.dart:423`). The notification time dialog lives in `showNotificationTimeDialog` (`lib/widgets/notification/notification_time_row.dart:154`). A reusable `SelectableWeekdays` widget already exists with an `isNotification` flag.

## Goals / Non-Goals

**Goals:**
- Let each reminder fire on its own subset of weekdays, intersected with the habit schedule.
- Support different reminder times on different weekdays (the motivating use case).
- Backward compatible: existing reminders keep current behavior.

**Non-Goals:**
- Per-habit (single) notification day set — rejected; it cannot express different times on different days.
- Changing how the habit *schedule* itself works.
- A separate "enabled" boolean on the day set.

## Decisions

### Days live on `HabitNotificationTime`, not on `Habit`
The motivating need ("remind me differently on weekdays vs weekends") requires two reminders with different times and different day sets on the same habit. A single habit-level day set cannot express that. Days therefore belong on each notification time. The dialog already edits a single slot, so the toggle scopes naturally.

*Alternative considered:* a single `Habit.notificationDays`. Rejected — fails the headline use case.

### Empty `days` = "follow schedule"; no extra boolean
State is carried by the list itself: empty → follow habit schedule (fire every appearing day); non-empty → restrict. Because the UI enforces ≥1 day when restricting, empty is never ambiguous. This avoids an extra `followSchedule` field and keeps serialization minimal. The toggle maps ON → empty, OFF → explicit set.

### Scheduling adds one gate
In `_scheduleHabitNotifications`, after the existing `appearsOnDay` check, add: `if (slot.days.isNotEmpty && !slot.days.contains(day.weekday)) continue;`. No new scheduling machinery.

### Weekly-fixed prevention vs generic tip
For weekly habits with fixed `selectedDaysAWeek`, the selector greys out non-scheduled weekdays (non-interactive) and toggle-off preselects only the habit's scheduled days — making the intersection provably non-empty. Tip: "Habit will never appear on disabled days, to change this edit your scheduling options." For monthly, custom, and flexible-weekly habits we cannot cheaply constrain the days, so we only show a generic explanatory tip. Daily habits show no tip.

*Why flexible-weekly still gets a tip:* a flexible weekly habit (e.g. 3×/week, no fixed days) appears every day until its target is met, then stops — so a chosen weekday may not actually fire. The generic tip covers this.

### Change detection must include `days`
`Habit._sameNotificationList` (`habit.dart:1027`) currently compares only `id` and `minutesOfDay`. It must also compare `days`, or a day-only edit is treated as no-change, never timestamped, and lost on merge. `toMap`/`fromMap`/`copy` on `HabitNotificationTime` and `Habit` must round-trip `days`.

### Row label
`NotificationTimeRow` shows localized day initials (comma-separated) when restricted, else the existing label. Reuses the same locale weekday mapping used elsewhere.

## Risks / Trade-offs

- **Sync drops day-only edits** → include `days` in `_sameNotificationList`; add a test for a time-equal, days-different pair.
- **Hive adapter regen** → `HabitNotificationTime` is serialized into `Habit`; run `build_runner`. Old data must deserialize to empty `days` (default in `fromMap`). Verify round-trip with legacy fixtures.
- **Empty intersection on monthly/custom/flexible** → unpreventable cheaply; mitigated by the generic tip only.
- **Dialog height jump** when selector/tip animate in → use the existing `AnimatedSwitcher` (Fade + Size) pattern from `weekly_schedule_dialog.dart`.

## Migration Plan

1. Add `days` to `HabitNotificationTime` (default empty), update `toMap`/`fromMap`/`copy`.
2. Regenerate Hive adapters; confirm legacy habits load with empty `days`.
3. Update `Habit` (`_sameNotificationList`, slot copy in `copy`/`copyResetCompletion`/`merge`/`applyMerge`).
4. Add the scheduling gate.
5. Update the dialog and row UI; add ARB keys.
6. No rollback data concern — empty `days` is the legacy behavior, so reverting the code leaves data readable.

## Open Questions

- None blocking. Exact localized day-initial format (single letter vs short label) follows existing `loc.mon`/etc. conventions.
