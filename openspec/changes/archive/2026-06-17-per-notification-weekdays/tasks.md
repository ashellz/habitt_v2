## 1. Data model

- [x] 1.1 Add `List<int> days` (default `[]`) to `HabitNotificationTime` (`lib/models/habit_notification_time.dart`); update `copy`, `toMap`, and `fromMap` (default empty when missing/legacy).
- [x] 1.2 Update `Habit._sameNotificationList` (`lib/models/habit.dart`) to also compare `days`.
- [x] 1.3 Verify slot copying paths carry `days`: `Habit.copy`, `copyResetCompletion`, `merge`, `applyMerge` (they `.copy()` slots, so 1.1 covers them — confirm).
- [x] 1.4 Regenerate Hive adapters: `flutter pub run build_runner build --delete-conflicting-outputs`.

## 2. Scheduling

- [x] 2.1 In `NotificationService._scheduleHabitNotifications` (`lib/services/notification_service.dart`), after the `appearsOnDay` check, skip a slot when `slot.days.isNotEmpty && !slot.days.contains(day.weekday)`.

## 3. Localization

- [x] 3.1 Add ARB keys at the bottom of `lib/l10n/app_en.arb` (and other locales): "Follow habit schedule" toggle label, weekly-fixed constraint tip ("Habit will never appear on disabled days, to change this edit your scheduling options"), and the generic schedule-dependency tip.
- [x] 3.2 Run `flutter gen-l10n` (or build_runner) to regenerate `AppLocalizations`.

## 4. Dialog UI

- [x] 4.1 Convert `showNotificationTimeDialog` to accept the current slot's `days` and an `isHabit`/schedule context; pass selected `days` back via `onTimeSelected` (or a new callback).
- [x] 4.2 Add the "Follow habit schedule" toggle (ON by default; OFF when editing a slot with non-empty `days`).
- [x] 4.3 On toggle OFF, animate in `SelectableWeekdays` (reuse `isNotification` flag) using the `AnimatedSwitcher` Fade+Size pattern from `weekly_schedule_dialog.dart`.
- [x] 4.4 Preselect days on toggle-off: all selectable days, or the habit's scheduled days for weekly-fixed.
- [x] 4.5 For weekly-fixed habits, grey out / disable non-scheduled weekdays in the selector.
- [x] 4.6 Show the tip: none for daily, constraint tip for weekly-fixed, generic tip for monthly/custom/flexible-weekly. Match the weekly schedule dialog's tip font/color/size.
- [x] 4.7 Disable the dialog's save button (`primaryButtonEnabled`) when toggle is OFF and no day is selected.

## 5. Row UI

- [x] 5.1 In `NotificationTimeRow` (`lib/widgets/notification/notification_time_row.dart`), when the slot's `days` is non-empty, show localized day initials comma-separated in place of the `loc.time2` label; otherwise keep the existing label.

## 6. Tests

- [x] 6.1 Model test: a time-equal, days-different pair of `HabitNotificationTime` is detected as a change by `_sameNotificationList` and survives `Habit.merge`.
- [x] 6.2 Model test: legacy serialized reminder (no `days`) loads with empty `days`.
- [x] 6.3 Scheduling test: restricted slot fires only on intersection of habit schedule and selected weekdays; empty `days` fires on every appearing day.
