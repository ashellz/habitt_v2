## Why

"Anytime" habits — weekly or monthly habits with no specific selected days — disappear from the habit list after a single completion, even when the user's target is greater than 1 (e.g., "exercise 3× per week, any day"). This is caused by a state management bug where `weeklyTarget`/`monthlyTarget` is incorrectly reset to 1 when the days setter is called during cancel/restore operations, and by `toggleWeeklyDay`/`toggleMonthlyDay` resetting the target to 1 when all days are deselected.

## What Changes

- Fix `ScheduleDialogSnapshot.restore()` so that `weeklyTarget`/`monthlyTarget` is set **after** `selectedDaysAWeek`/`selectedDaysAMonth`, preventing the days setter from overriding the restored target.
- Fix `WeeklyScheduleDialog._handleExitAttempt()` so `selectedDaysAWeek` is set before `weeklyTarget` (same ordering fix).
- Fix `toggleWeeklyDay()` and `toggleMonthlyDay()` in `StateProvider` to not reset the target to 1 when the last selected day is removed — instead preserve the existing target so the user's "anytime" target is retained when they clear selected days.
- Fix the `set selectedDaysAWeek`/`set selectedDaysAMonth` setters to only auto-sync the target when adding days (not when clearing them).

## Capabilities

### New Capabilities
- `anytime-habit-target`: The per-period target for anytime (no selected days) weekly/monthly habits is independently preserved from the days-selection state, so a "3× per week, any day" habit correctly remains visible until the full target is met.

### Modified Capabilities
<!-- none -->

## Impact

- `lib/providers/state_provider.dart` — setters `selectedDaysAWeek`, `selectedDaysAMonth`, `toggleWeeklyDay`, `toggleMonthlyDay`
- `lib/widgets/dialogs/schedules/schedule_dialog_snapshot.dart` — `restore()`
- `lib/widgets/dialogs/schedules/weekly_schedule_dialog.dart` — `_handleExitAttempt()`
- No model changes, no Hive schema changes, no breaking API changes
